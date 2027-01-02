#!/usr/bin/env -S uv run --no-project --script
# /// script
# requires-python = ">=3.12"
# dependencies = ["playwright==1.58.0", "pyyaml==6.0.3"]
# ///
"""在本機以和 CloudFront 相同的網址與標頭提供官網，再用 Chrome 開啟檢查；用法見 --help 或 ../website.md

使用電腦已安裝的 Chrome 與暫時的設定檔，不會動到使用者開著的瀏覽器視窗

環境變數：
  BL_OUT  存放截圖的資料夾 (必填，放在 repo 之外)
"""

import argparse
import http.server
import json
import os
import re
import sys
import threading
from pathlib import Path

import yaml
from playwright.sync_api import sync_playwright

WEBSITE = Path(__file__).resolve().parents[4] / "apps/website"


class TemplateLoader(yaml.SafeLoader):
    """讀取 CloudFormation 模板，!Ref 等標記只保留內容"""


TemplateLoader.add_multi_constructor(
    "!",
    lambda loader, _, node: loader.construct_scalar(node)
    if isinstance(node, yaml.ScalarNode)
    else loader.construct_sequence(node),
)


def read_deployment():
    """由部署腳本讀取網址與檔案的對應，由模板讀取標頭、首頁與找不到頁面時的路徑，設定改變時這裡跟著改變"""
    script = (WEBSITE / "scripts/deploy.sh").read_text()
    pages = {
        f"/{key}": (WEBSITE / "public" / name, quoted or plain)
        for name, key, quoted, plain in re.findall(r'^upload (\S+) (\S+) (?:"([^"]+)"|(\S+))$', script, re.MULTILINE)
    }
    resources = yaml.load((WEBSITE / "infra/site.yaml").read_text(), TemplateLoader)["Resources"]
    distribution = resources["Distribution"]["Properties"]["DistributionConfig"]
    security = resources["SecurityHeaders"]["Properties"]["ResponseHeadersPolicyConfig"]["SecurityHeadersConfig"]
    headers = {
        "Content-Security-Policy": security["ContentSecurityPolicy"]["ContentSecurityPolicy"].strip(),
        "X-Frame-Options": security["FrameOptions"]["FrameOption"],
        "Referrer-Policy": security["ReferrerPolicy"]["ReferrerPolicy"],
    }
    if "ContentTypeOptions" in security:
        headers["X-Content-Type-Options"] = "nosniff"
    not_found = distribution["CustomErrorResponses"][0]
    if not pages:
        sys.exit("錯誤：deploy.sh 的 upload 寫法已經改變，請更新這個腳本")
    return pages, headers, "/" + distribution["DefaultRootObject"], not_found["ResponsePagePath"], not_found["ResponseCode"]


def start_server():
    pages, headers, root, not_found, not_found_status = read_deployment()

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            path = self.path.split("?")[0]
            path = root if path == "/" else path
            file, content_type = pages.get(path, pages[not_found])
            body = file.read_bytes()
            self.send_response(200 if path in pages else not_found_status)
            for name, value in {**headers, "Content-Type": content_type, "Content-Length": str(len(body))}.items():
                self.send_header(name, value)
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_):
            pass

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return f"http://127.0.0.1:{server.server_port}"


def main():
    parser = argparse.ArgumentParser(description="開啟官網的一個網址，印出結果並截圖；結束時自動關閉")
    parser.add_argument("path", help="例如 /privacy、/privacy#en、/、/none")
    parser.add_argument("name", help="截圖的名稱，存成 $BL_OUT/<名稱>.png")
    parser.add_argument("--click", action="append", default=[], help="依序點擊的連結文字，可以重複")
    parser.add_argument("--width", type=int, default=390, help="視窗寬度，預設是手機的 390")
    parser.add_argument("--dark", action="store_true", help="深色外觀")
    parser.add_argument("--text-scale", type=int, default=100, help="瀏覽器的文字大小，百分比")
    parser.add_argument("--full", action="store_true", help="截下整頁，不只目前看得到的範圍")
    arguments = parser.parse_args()
    if not os.environ.get("BL_OUT"):
        sys.exit("錯誤：沒有設定 BL_OUT")
    output = Path(os.environ["BL_OUT"])
    output.mkdir(parents=True, exist_ok=True)

    address = start_server()
    problems = []
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(channel="chrome")
        page = browser.new_context(
            viewport={"width": arguments.width, "height": 844},
            color_scheme="dark" if arguments.dark else "light",
        ).new_page()

        # 外部網址一律擋下並記為問題，驗證時不連到其他網站
        def block_external(route):
            if route.request.url.startswith(address):
                route.continue_()
            else:
                problems.append(f"要求外部網址：{route.request.url}")
                route.abort()

        def record_response(response):
            print(f"{response.status} {response.url.removeprefix(address)}")
            if response.status >= 400 and not response.request.is_navigation_request():
                problems.append(f"{response.status}：{response.url.removeprefix(address)}")

        def record_console(message):
            # 讀不到的檔案由 record_response 記錄；找不到頁面的 404 是預期的結果
            if "status of 404" in message.text:
                return
            if message.type in ("error", "warning"):
                problems.append(f"{message.type}：{message.text}")

        page.route("**/*", block_external)
        page.on("console", record_console)
        page.on("pageerror", lambda error: problems.append(f"例外：{error}"))
        page.on("response", record_response)
        if arguments.text_scale != 100:
            # 和使用者在 Chrome 設定更改字級相同：改變 rem 的基準
            session = page.context.new_cdp_session(page)
            size = round(16 * arguments.text_scale / 100)
            session.send("Page.setFontSizes", {"fontSizes": {"standard": size, "fixed": size}})
        page.goto(address + arguments.path)
        for text in arguments.click:
            page.get_by_role("link", name=text, exact=True).first.click()
            page.wait_for_load_state()
        page.wait_for_timeout(300)
        report = page.evaluate(
            """() => {
                const visible = [...document.querySelectorAll('h1, h2')].filter((element) => {
                    const box = element.getBoundingClientRect();
                    return box.bottom > 0 && box.top < innerHeight;
                });
                return {
                    title: document.title,
                    fragment: location.hash,
                    headingsInView: visible.map((element) => element.textContent.trim()),
                    horizontalOverflow: document.documentElement.scrollWidth - innerWidth,
                    brokenAnchors: [...document.querySelectorAll('a[href^="#"]')]
                        .filter((link) => !document.getElementById(link.getAttribute('href').slice(1)))
                        .map((link) => link.getAttribute('href')),
                };
            }"""
        )
        file = output / f"{arguments.name}.png"
        page.screenshot(path=file, full_page=arguments.full)
        report["path"] = page.url.removeprefix(address)
        browser.close()
    print(json.dumps({**report, "problems": problems}, ensure_ascii=False, indent=2))
    print(file)


if __name__ == "__main__":
    main()
