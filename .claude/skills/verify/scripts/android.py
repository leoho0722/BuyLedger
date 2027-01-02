#!/usr/bin/env -S uv run --no-project --script
# /// script
# requires-python = ">=3.12"
# ///
"""在 Android 模擬器上建置、操作 BuyLedger 並留下證據；用法見 --help 或 ../android.md

模擬器以唯讀方式開啟：安裝的 App、帳本、設定與時間在關閉後全部消失，不會改到 AVD

環境變數：
  BL_OUT        存放截圖、畫面內容與 log 的資料夾 (必填，放在 repo 之外)
  ANDROID_HOME  Android SDK 的位置，預設是 ~/Library/Android/sdk
"""

import argparse
import base64
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path
from xml.etree import ElementTree

PACKAGE = "com.leoho.buyledger"
READER = "com.leoho.buyledger.verify"
LEDGER = "files/BuyLedger-shared"
SEED_FILES = "cache/verify-seed/files/BuyLedger-shared"
# 避開 Android Studio 與 emulator 預設使用的 5554 起的連接埠
PORT = 5640
SERIAL = f"emulator-{PORT}"

SKILL = Path(__file__).resolve().parent.parent
ANDROID = SKILL.parents[2] / "apps/android"
APKS = [
    ANDROID / "app/build/outputs/apk" / name
    for name in ("debug/app-debug.apk", "androidTest/debug/app-debug-androidTest.apk")
]
SDK = Path(os.environ.get("ANDROID_HOME") or Path.home() / "Library/Android/sdk")
ADB = SDK / "platform-tools/adb"

# 電腦的 ~/.gradle/gradle.properties 可能有測試環境的設定，一律換成空的，App 才不會連到後端或 Firebase
NO_BACKEND = [
    f"-Pbuyledger.{name}="
    for name in (
        "backend.testHost", "backend.productionHost", "firebase.projectId",
        "firebase.projectNumber", "firebase.appId", "firebase.apiKey",
    )
]


def fail(message):
    sys.exit(f"錯誤：{message}")


def output_directory():
    value = os.environ.get("BL_OUT")
    if not value:
        fail("沒有設定 BL_OUT")
    path = Path(value).resolve()
    path.mkdir(parents=True, exist_ok=True)
    return path


def adb(*arguments, check=True, timeout=60, **options):
    """只操作這個腳本開啟的模擬器，不會碰到其他裝置"""
    try:
        result = subprocess.run(
            [ADB, "-s", SERIAL, *arguments], capture_output=True, timeout=timeout, **options
        )
    except subprocess.TimeoutExpired:
        fail(f"adb {arguments[0]} 超過 {timeout} 秒沒有回應")
    if check and result.returncode != 0:
        fail(f"adb {' '.join(map(str, arguments))[:200]}：{(result.stderr or result.stdout).decode(errors='replace').strip()}")
    return result


def shell(command, **options):
    return adb("shell", command, **options).stdout.decode(errors="replace").strip()


# ---- 模擬器 ----


def emulator_pid():
    """自己開啟的模擬器的行程編號；編號可能已經給了別的程式，所以一起比對連接埠"""
    record = output_directory() / "emulator.pid"
    if not record.exists():
        return None
    pid = int(record.read_text())
    command = subprocess.run(["ps", "-o", "command=", "-p", str(pid)], capture_output=True, text=True).stdout
    return pid if "-avd" in command and f"-port {PORT}" in command else None


def boot(arguments):
    """開啟模擬器並等到可以操作；上一次中途停止時接著等，不另外開一台"""
    pid = emulator_pid()
    if pid:
        command = subprocess.run(["ps", "-o", "command=", "-p", str(pid)], capture_output=True, text=True).stdout
        if f"-avd {arguments.avd} " not in command:
            fail("自己開啟的模擬器是另一個 AVD，先執行 stop")
    else:
        start_emulator(arguments)
    deadline = time.monotonic() + 300
    while adb("shell", "getprop sys.boot_completed", check=False).stdout.strip() != b"1":
        if not emulator_pid():
            fail(f"模擬器沒有開啟，見 {output_directory() / 'emulator.log'}")
        if time.monotonic() > deadline:
            stop(arguments)
            fail("5 分鐘內沒有開完機")
        time.sleep(2)
    # 畫面靜止時才讀得到內容，轉場也會讓截圖拍到一半
    for name in ("window_animation_scale", "transition_animation_scale", "animator_duration_scale"):
        shell(f"settings put global {name} 0")
    # 電腦忙碌時，系統的「沒有回應」視窗會蓋住 App；App 自己當掉或沒有回應時由 logs 列出
    shell("settings put global hide_error_dialogs 1")
    zone = shell("getprop persist.sys.timezone")
    if zone not in ("Etc/UTC", "UTC", "GMT"):
        fail(f"模擬器的時區是 {zone}，不是 UTC，日期會和種子與 iOS 不同")
    print(f"已開啟 {arguments.avd} ({SERIAL})，Android {shell('getprop ro.build.version.release')}，時區 {zone}")


def start_emulator(arguments):
    devices = subprocess.run([ADB, "devices"], capture_output=True, text=True, check=True).stdout.splitlines()[1:]
    if running := [line.split()[0] for line in devices if line.startswith("emulator-")]:
        fail(f"已經有模擬器在執行 ({'、'.join(running)})，可能是其他工作開的；不要關掉它，等它結束再開始")
    available = subprocess.run([SDK / "emulator/emulator", "-list-avds"], capture_output=True, text=True).stdout.split()
    if arguments.avd not in available:
        fail(f"沒有 {arguments.avd}，目前有：{'、'.join(available)}")

    output = output_directory()
    command = [
        SDK / "emulator/emulator", "-avd", arguments.avd, "-port", str(PORT),
        "-read-only", "-no-snapshot", "-no-audio", "-no-boot-anim",
        # 種子的日期以 UTC 推算，iOS 的測試模式也固定在 GMT
        "-timezone", "Etc/UTC",
    ]
    if not arguments.window:
        command.append("-no-window")
    with open(output / "emulator.log", "w") as log:
        process = subprocess.Popen(command, stdout=log, stderr=log, stdin=subprocess.DEVNULL, start_new_session=True)
    (output / "emulator.pid").write_text(str(process.pid))


def stop(_):
    pid = emulator_pid()
    if pid:
        adb("emu", "kill", check=False)
        deadline = time.monotonic() + 30
        while emulator_pid() and time.monotonic() < deadline:
            time.sleep(0.5)
        if emulator_pid():
            os.killpg(pid, signal.SIGKILL)
    (output_directory() / "emulator.pid").unlink(missing_ok=True)
    print("模擬器已關閉" if pid else "沒有自己開啟的模擬器")


def require_emulator():
    if not emulator_pid():
        fail("模擬器沒有開啟，先執行 boot")


def clock(arguments):
    """固定模擬器的時間；帳本的「今天」與「本月」依它決定"""
    require_emulator()
    moment = datetime.fromisoformat(arguments.time)
    if moment.tzinfo is None:
        fail("時間要有時區，例如 2026-04-30T00:00:00Z")
    if b"cannot run as root" in adb("root", check=False).stdout:
        fail("這個 AVD 的映像檔不能改時間，改用 BuyLedger_API_36")
    adb("wait-for-device")
    shell("settings put global auto_time 0")
    shell(f"date @{int(moment.timestamp())}")
    print("模擬器的時間：" + shell("date"))


# ---- 建置與帳本 ----


def build(_):
    log = output_directory() / "gradle.log"
    sources = SKILL / "android"
    command = [
        "./gradlew", "--console=plain", "--init-script", sources / "verify.init.gradle",
        f"-Dbuyledger.verify.seed={sources / 'seed'}", *NO_BACKEND,
        ":app:assembleDebug", ":app:assembleDebugAndroidTest",
    ]
    # 建置失敗時不留下舊的 App，否則 install 會裝到它
    for apk in APKS:
        apk.unlink(missing_ok=True)
    with open(log, "w") as file:
        result = subprocess.run(
            command, cwd=ANDROID, stdout=file, stderr=file, env={**os.environ, "ANDROID_HOME": str(SDK)}
        )
    if result.returncode != 0:
        lines = [line for line in log.read_text().splitlines() if re.match(r"e: |\* What|> |FAILURE", line)]
        fail("建置失敗，完整內容在 " + str(log) + "\n" + "\n".join(line[:300] for line in lines[-15:]))
    require_no_backend()
    print("建置完成")


def require_no_backend():
    """其他建置使用同一個輸出位置，而且可能帶入測試環境的設定，所以安裝之前也要檢查"""
    config = ANDROID / "app/build/generated/source/buildConfig/debug/com/leoho/buyledger/BuildConfig.java"
    if re.search(r'String (BACKEND_HOST|FIREBASE_\w+) = "[^"]', config.read_text()):
        fail("建置出來的 App 有後端或 Firebase 的設定，不可以用來驗證；重新執行 build")


def version_key(path):
    """以數字比較版本，37.0 排在 9.0 後面"""
    return [int(part) for part in re.findall(r"\d+", path.name)]


def build_reader():
    """以 SDK 的工具編譯讀取畫面的小 App，幾秒內完成"""
    source, work = SKILL / "android/reader", output_directory() / "reader"
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir()
    tools = max((SDK / "build-tools").iterdir(), key=version_key)
    platform = max((SDK / "platforms").glob("android-*"), key=version_key) / "android.jar"
    java_home = subprocess.run(["/usr/libexec/java_home"], capture_output=True, text=True, check=True).stdout.strip()
    environment = {**os.environ, "JAVA_HOME": java_home, "PATH": f"{java_home}/bin:{os.environ['PATH']}"}
    apk = work / "reader.apk"
    for command in (
        ["javac", "--release", "17", "-proc:none", "-cp", platform, "-d", work / "classes", source / "ScreenReader.java"],
        [tools / "aapt2", "link", "-I", platform, "--manifest", source / "AndroidManifest.xml", "-o", apk],
        [tools / "d8", "--min-api", "36", "--lib", platform, "--output", work, work / "classes/com/leoho/buyledger/verify/ScreenReader.class"],
        ["zip", "-q", "-j", apk, work / "classes.dex"],
        ["keytool", "-genkeypair", "-keystore", work / "key.jks", "-storepass", "verify", "-alias", "verify",
         "-keyalg", "EC", "-dname", "CN=verify", "-validity", "30"],
        [tools / "apksigner", "sign", "--ks", work / "key.jks", "--ks-pass", "pass:verify", apk],
    ):
        result = subprocess.run(command, capture_output=True, text=True, env=environment)
        if result.returncode != 0:
            fail(f"讀取畫面的程式編譯失敗 ({Path(command[0]).name})：{result.stderr or result.stdout}")
    return apk


def install(_):
    require_emulator()
    # 每次編譯的簽章都不同，不能直接覆蓋
    adb("uninstall", READER, check=False)
    adb("install", "-t", build_reader(), timeout=300)
    for apk in APKS:
        if not apk.exists():
            fail("還沒有建置，先執行 build")
    require_no_backend()
    for apk in APKS:
        adb("install", "-r", "-t", apk, timeout=300)
    set_language("zh-TW")
    print("已安裝，App 的語言是正體中文")


def set_language(tag):
    shell(f"cmd locale set-app-locales {PACKAGE} --locales {tag}")


def language(arguments):
    require_emulator()
    set_language(arguments.tag)


def reset(_):
    """清除 App 的帳本與設定，和第一次安裝相同；語言跟著清除，所以重新設定"""
    require_emulator()
    shell(f"pm clear {PACKAGE}")
    set_language("zh-TW")
    print("App 已恢復成第一次安裝的狀態")


def replace_ledger(command, **options):
    """停止 App 之後換掉整個帳本目錄；使用中的帳本被換掉時，App 會看到一半的內容"""
    shell(f"am force-stop {PACKAGE}")
    adb("shell", f"run-as {PACKAGE} sh -c 'rm -rf {LEDGER} && mkdir -p {LEDGER} && {command}'", **options)
    if "BuyLedger-shared.db" not in shell(f"run-as {PACKAGE} ls {LEDGER}"):
        fail("帳本沒有放進 App")


def seed(arguments):
    require_emulator()
    profile = re.sub(r"(?<=[a-z])(?=[A-Z])", "_", arguments.profile).upper()
    options = f"-e profile {profile}" + (f" -e now {arguments.now}" if arguments.now else "")
    result = shell(
        f"am instrument -w {options} -e class com.leoho.buyledger.verify.VerifySeed "
        f"{PACKAGE}.test/com.leoho.buyledger.testing.BuyLedgerTestRunner",
        timeout=180,
    )
    if "OK (1 test)" not in result:
        fail("種子沒有寫入：\n" + result[-2000:])
    replace_ledger(f"cp -R {SEED_FILES}/. {LEDGER}/ && rm -rf cache/verify-seed")
    print(f"App 的帳本已換成種子 {profile}")


def import_ledger(arguments):
    require_emulator()
    source = Path(arguments.directory)
    if not (source / "BuyLedger-shared.db").exists():
        fail(f"{source} 裡沒有 BuyLedger-shared.db")
    archive = subprocess.run(
        ["tar", "--no-xattrs", "--no-mac-metadata", "-C", source, "-cf", "-", "."], capture_output=True, check=True
    ).stdout
    replace_ledger(f"tar -xf - -C {LEDGER}", input=archive)
    print("App 的帳本已換成匯入的帳本")


def export_ledger(arguments):
    require_emulator()
    destination = Path(arguments.directory)
    if destination.exists():
        fail(f"{destination} 已經存在，換一個名稱")
    shell(f"am force-stop {PACKAGE}")
    if "BuyLedger-shared.db" not in shell(f"run-as {PACKAGE} ls {LEDGER}", check=False):
        fail("App 沒有安裝，或還沒有帳本")
    destination.mkdir(parents=True)
    archive = adb("exec-out", f"run-as {PACKAGE} tar -C {LEDGER} -cf - .").stdout
    subprocess.run(["tar", "-C", destination, "-xf", "-"], input=archive, check=True)
    print(f"帳本已複製到 {destination}")


# ---- 畫面 ----


def read_screen(text=None):
    """由 ScreenReader 讀取畫面；有 text 時先以它取代輸入中欄位的內容"""
    option = f"-e text '{base64.b64encode(text.encode()).decode()}' " if text is not None else ""
    result = shell(f"am instrument -w -r {option}{READER}/.ScreenReader")
    if problem := re.search(r"INSTRUMENTATION_RESULT: problem=(.*)", result):
        return None, problem[1]
    if screen := re.search(r"INSTRUMENTATION_RESULT: screen=(\S+)", result):
        return json.loads(base64.b64decode(screen[1])), ""
    return None, result[-500:]


def capture(text=None):
    """讀取畫面上有內容或可以操作的元素，寫進 screen.txt"""
    for _ in range(3):
        nodes, problem = read_screen(text)
        # 填入文字不重試：已經填入時再做一次，可能改到別的欄位
        if nodes is not None or text is not None:
            break
        time.sleep(1)
    if nodes is None:
        fail("讀不到畫面：" + problem)
    elements = []
    for node in nodes:
        actions = [name for name in ("clickable", "scrollable") if node[name]]
        if not (actions or node["text"] or node["description"] or node["state"]):
            continue
        states = [name for name in ("checked", "selected", "focused", "disabled") if node[name]]
        elements.append({
            "ref": f"e{len(elements) + 1}", "actions": actions, "kind": node["kind"].rsplit(".", 1)[-1],
            "text": node["text"], "description": node["description"],
            "states": states + [node[name] for name in ("state", "error") if node[name]], "bounds": node["bounds"],
        })
    output = output_directory()
    (output / "screen.json").write_text(json.dumps(elements, ensure_ascii=False))
    lines = [
        "|".join([
            item["ref"], ",".join(item["actions"]), item["kind"], item["text"], item["description"],
            "；".join(item["states"]), " ".join(map(str, item["bounds"])),
        ]).replace("\n", " ")
        for item in elements
    ]
    (output / "screen.txt").write_text("\n".join(lines) + "\n")
    return elements, lines


def find(target):
    """找出文字或說明完全相同的元素；有多個時不猜，交給呼叫端以 ref 指定"""
    if re.fullmatch(r"e\d+", target):
        record = output_directory() / "screen.json"
        elements = json.loads(record.read_text()) if record.exists() else []
        matches = [item for item in elements if item["ref"] == target]
        if not matches:
            fail("最近一次 snap 沒有這個 ref")
        return matches[0]
    elements, lines = capture()
    found = [index for index, item in enumerate(elements) if target in (item["text"], item["description"])]
    if not found:
        fail(f"畫面上沒有「{target}」，以 snap 確認，或先捲動")
    if len(found) > 1:
        fail(f"「{target}」有 {len(found)} 個，改用 ref 指定：\n" + "\n".join(lines[index] for index in found))
    return elements[found[0]]


def center(item):
    left, top, right, bottom = item["bounds"]
    return (left + right) // 2, (top + bottom) // 2


def snap(arguments):
    require_emulator()
    _, lines = capture()
    shown = [line for line in lines if arguments.text in line] if arguments.text else lines
    if not shown:
        fail(f"畫面上沒有「{arguments.text}」")
    print("\n".join(shown))


def tap(arguments):
    require_emulator()
    item = find(arguments.target)
    before = (output_directory() / "screen.txt").read_text()
    shell("input tap {} {}".format(*center(item)))
    time.sleep(0.5)
    capture()
    if before == (output_directory() / "screen.txt").read_text():
        print("注意：點擊後畫面內容沒有變化", file=sys.stderr)


def type_number(arguments):
    """以鍵盤逐字輸入；注音鍵盤會轉換英文字母，所以只接受數字"""
    require_emulator()
    if not re.fullmatch(r"[0-9.]+", arguments.text):
        fail("type 只能輸入數字與小數點，其他文字用 fill")
    shell(f"input text {arguments.text}")
    time.sleep(0.5)
    capture()


def fill(arguments):
    require_emulator()
    capture(arguments.text)
    time.sleep(0.5)
    capture()


def key(arguments):
    require_emulator()
    shell(f"input keyevent KEYCODE_{arguments.name.upper()}")
    time.sleep(0.5)


def wait(arguments):
    require_emulator()
    deadline = time.monotonic() + arguments.seconds
    while True:
        elements, _ = capture()
        if any(arguments.text in (item["text"], item["description"]) for item in elements):
            return
        if time.monotonic() > deadline:
            fail(f"{arguments.seconds} 秒內沒有出現「{arguments.text}」")
        time.sleep(0.5)


def swipe(arguments):
    """在元素內滑動；方向是手指移動的方向，up 會看到下面的內容"""
    require_emulator()
    item = find(arguments.target)
    if "scrollable" not in item["actions"]:
        fail("這個元素不能捲動；每次操作之後 ref 會重新編號，先 snap 再選標示 scrollable 的元素")
    left, top, right, bottom = item["bounds"]
    x, y = center(item)
    # 從內側開始，避開邊緣的返回手勢與分頁列
    width, height = int((right - left) * 0.3), int((bottom - top) * 0.3)
    horizontal, vertical = {"up": (0, -1), "down": (0, 1), "left": (-1, 0), "right": (1, 0)}[arguments.direction]
    start = (x - horizontal * width, y - vertical * height)
    end = (x + horizontal * width, y + vertical * height)
    shell("input swipe {} {} {} {} 500".format(*start, *end))
    time.sleep(0.7)
    capture()


def shot(arguments):
    require_emulator()
    path = output_directory() / f"{arguments.name}.png"
    path.write_bytes(adb("exec-out", "screencap -p").stdout)
    print(path)


def launch(arguments):
    """重新開啟 App；第一次開啟時選擇不收集使用紀錄"""
    require_emulator()
    shell(f"am force-stop {PACKAGE}")
    adb("logcat", "-c", check=False)
    shell(f"am start -W -n {PACKAGE}/.MainActivity")
    decline, last_tab = resource_texts("launch_onboarding_button_decline"), resource_texts("common_action_label_more")
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        elements, _ = capture()
        consent = [item for item in elements if item["text"] in decline]
        if consent and arguments.keep_consent or any(item["text"] in last_tab for item in elements):
            return
        if consent:
            shell("input tap {} {}".format(*center(consent[0])))
        time.sleep(1)
    fail("60 秒內沒有看到主畫面，以 snap、shot 與 logs 確認")


def resource_texts(name):
    """一則字串資源在各語言的文字"""
    return {
        item.text
        for folder in ("values", "values-en")
        for file in (ANDROID / "app/src/main/res" / folder).glob("*.xml")
        for item in ElementTree.parse(file).getroot().iter("string")
        if item.get("name") == name
    }


def logs(_):
    """當機、沒有回應，以及 App 行程的警告與錯誤；launch 之後的才會列出"""
    require_emulator()
    crash = adb("logcat", "-d", "-b", "crash").stdout.decode(errors="replace")
    pid = shell(f"pidof {PACKAGE}", check=False)
    app = adb("logcat", "-d", f"--pid={pid}", "*:W").stdout.decode(errors="replace") if pid else "App 沒有在執行\n"
    stuck = [line for line in adb("logcat", "-d", "-b", "system").stdout.decode(errors="replace").splitlines() if f"ANR in {PACKAGE}" in line]
    print("當機紀錄：\n" + crash + "\nApp 沒有回應：\n" + "\n".join(stuck) + "\n\nApp 的警告：\n" + app)


def forward(arguments):
    require_emulator()
    result = adb(*arguments.arguments, check=False)
    sys.stdout.buffer.write(result.stdout)
    sys.stderr.buffer.write(result.stderr)
    sys.exit(result.returncode)


def main():
    parser = argparse.ArgumentParser(description="在 Android 模擬器上操作 BuyLedger")
    commands = parser.add_subparsers(required=True, metavar="指令")

    def add(name, action, description, *parameters):
        command = commands.add_parser(name, help=description, description=description)
        for names, options in parameters:
            command.add_argument(*names, **options)
        command.set_defaults(action=action)

    add("boot", boot, "開啟模擬器；已經有別的模擬器時拒絕",
        (["avd"], {"nargs": "?", "default": "BuyLedger_API_36"}), (["--window"], {"action": "store_true", "help": "顯示視窗"}))
    add("clock", clock, "固定模擬器的時間", (["time"], {"help": "例如 2026-04-30T00:00:00Z"}))
    add("build", build, "建置 Debug 版與放種子的程式，不含後端與 Firebase 的設定")
    add("install", install, "安裝到模擬器")
    add("reset", reset, "清除 App 的帳本與設定")
    add("language", language, "更改 App 的語言", (["tag"], {"choices": ["zh-TW", "en"]}))
    add("seed", seed, "停止 App，以種子取代它的帳本",
        (["profile"], {"help": "SeedProfile 的名稱，例如 FULL_ORDERS 或 fullOrders"}),
        (["--now"], {"help": "種子的今天，預設是模擬器的時間"}))
    add("import", import_ledger, "停止 App，以電腦上的帳本目錄取代 App 的帳本", (["directory"], {}))
    add("export", export_ledger, "停止 App，把帳本目錄複製到電腦", (["directory"], {}))
    add("launch", launch, "重新開啟 App，並略過第一次的同意頁",
        (["--keep-consent"], {"action": "store_true", "help": "停在同意頁"}))
    add("snap", snap, "列出畫面元素 (ref|動作|種類|文字|說明|狀態與金額|範圍)", (["text"], {"nargs": "?"}))
    add("tap", tap, "點擊文字或說明相同的元素，或 snap 列出的 ref", (["target"], {}))
    add("type", type_number, "以鍵盤在輸入中的數字欄位輸入", (["text"], {}))
    add("fill", fill, "取代輸入中欄位的內容，可以是中文；不經過鍵盤", (["text"], {}))
    add("key", key, "按下按鍵，例如 back、home、del", (["name"], {}))
    add("wait", wait, "等文字出現", (["text"], {}), (["seconds"], {"nargs": "?", "type": int, "default": 15}))
    add("swipe", swipe, "在可以捲動的元素內滑動", (["target"], {}), (["direction"], {"choices": ["up", "down", "left", "right"]}))
    add("shot", shot, "截圖存成 $BL_OUT/<名稱>.png", (["name"], {}))
    add("logs", logs, "列出當機紀錄與 App 的警告")
    add("adb", forward, "對這台模擬器執行其他 adb 指令", (["arguments"], {"nargs": argparse.REMAINDER}))
    add("stop", stop, "關閉自己開啟的模擬器，所有改動一起消失")
    arguments = parser.parse_args()
    arguments.action(arguments)


if __name__ == "__main__":
    main()
