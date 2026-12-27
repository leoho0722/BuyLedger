import java.awt.image.BufferedImage;
import java.io.File;
import java.nio.file.*;
import java.util.*;
import javax.imageio.ImageIO;

/** 逐張比對參考圖與這次畫出來的圖，印出不同的像素數、範圍、最大色差與最常見的顏色變化 */
class Diff {
    public static void main(String[] a) throws Exception {
        Path ref = Path.of(a[0]), out = Path.of(a[1]);
        String only = a.length > 2 ? a[2] : "";
        int files = 0, differing = 0;
        List<Path> all;
        try (var s = Files.walk(ref)) { all = s.filter(p -> p.toString().endsWith(".png")).sorted().toList(); }
        for (Path p : all) {
            Path q = out.resolve(ref.relativize(p));
            if (!p.toString().contains(only)) continue;
            files++;
            if (!Files.exists(q)) { System.out.println("MISSING " + ref.relativize(p)); continue; }
            BufferedImage x = ImageIO.read(p.toFile()), y = ImageIO.read(q.toFile());
            if (x.getWidth() != y.getWidth() || x.getHeight() != y.getHeight()) { System.out.println("SIZE " + p); continue; }
            long n = 0; int max = 0, l = 1 << 30, t = 1 << 30, r = -1, b = -1;
            Map<String, Integer> c = new HashMap<>();
            for (int j = 0; j < x.getHeight(); j++) for (int i = 0; i < x.getWidth(); i++) {
                int u = x.getRGB(i, j), v = y.getRGB(i, j);
                if (u == v) continue;
                n++; l = Math.min(l, i); r = Math.max(r, i); t = Math.min(t, j); b = Math.max(b, j);
                for (int k = 0; k < 32; k += 8) max = Math.max(max, Math.abs(((u >> k) & 255) - ((v >> k) & 255)));
                c.merge(String.format("%08x>%08x", u, v), 1, Integer::sum);
            }
            if (n == 0) continue;
            differing++;
            System.out.printf("DIFF %s pixels=%d (%.4f%%) max=%d box=%d,%d-%d,%d%n", ref.relativize(p).getFileName(), n, 100.0 * n / x.getWidth() / x.getHeight(), max, l, t, r, b);
            c.entrySet().stream().sorted((m, o) -> o.getValue() - m.getValue()).limit(8).forEach(e -> System.out.println("   " + e.getKey() + " x" + e.getValue()));
        }
        System.out.println("TOTAL files=" + files + " differing=" + differing);
    }
}
