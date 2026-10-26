import com.google.zxing.*;
import com.google.zxing.common.*;
import javax.imageio.ImageIO;
import java.io.*;
import java.awt.image.BufferedImage;

byte[] bytes = java.nio.file.Files.readAllBytes(java.nio.file.Path.of("D:/claudecode/qr.png"));
BufferedImage img = ImageIO.read(new ByteArrayInputStream(bytes));
int w = img.getWidth();
int h = img.getHeight();
byte[] lum = new byte[w * h];
for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
        int rgb = img.getRGB(x, y);
        int r = (rgb >> 16) & 0xff, g = (rgb >> 8) & 0xff, b = rgb & 0xff;
        lum[y * w + x] = (byte) ((r * 299 + g * 587 + b * 114) / 1000);
    }
}
LuminanceSource src = new LuminanceSource(w, h) {
    public byte[] getRow(int y, byte[] row) {
        if (row == null || row.length < w) row = new byte[w];
        System.arraycopy(lum, y * w, row, 0, w);
        return row;
    }
    public byte[] getMatrix() { return lum; }
};
BinaryBitmap bmp = new BinaryBitmap(new HybridBinarizer(src));
Result res = new MultiFormatReader().decode(bmp);
System.out.println("DECODED=" + res.getText());
System.out.println("SIZE=" + w + "x" + h);
/exit
