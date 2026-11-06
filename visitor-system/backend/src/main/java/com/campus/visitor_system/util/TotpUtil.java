package com.campus.visitor_system.util;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.ByteBuffer;
import java.security.SecureRandom;
import java.util.Base64;

/**
 * 基于时间的一次性密码（RFC 6238），用于生成每 5 分钟变化的通行短码。
 * 静态二维码截图转发就能冒用，动态短码过期即废，这是防冒充的核心。
 */
public final class TotpUtil {

    /** 时间片长度，秒。演示用 5 分钟，正式环境可以调回 60 */
    private static final long STEP_SECONDS = 300;

    private TotpUtil() {}

    /** 生成 32 字节随机密钥，Base64 编码后存库 */
    public static String newSecret() {
        byte[] buf = new byte[32];
        new SecureRandom().nextBytes(buf);
        return Base64.getEncoder().encodeToString(buf);
    }

    /** 当前时间片对应的 6 位短码 */
    public static String currentCode(String secret) {
        return codeAt(secret, System.currentTimeMillis() / 1000 / STEP_SECONDS);
    }

    /** 距离当前短码失效还有多少秒，客户端据此倒计时 */
    public static int secondsLeft() {
        long now = System.currentTimeMillis() / 1000;
        return (int) (STEP_SECONDS - (now % STEP_SECONDS));
    }

    /**
     * 校验短码。同时接受当前与上一个时间片，容忍手机与服务器的时钟偏差；
     * 再往前的时间片一律拒绝，保证过期码不能用。
     */
    public static boolean verify(String secret, String input) {
        if (secret == null || secret.isEmpty() || input == null || input.isEmpty()) {
            return false;
        }
        long step = System.currentTimeMillis() / 1000 / STEP_SECONDS;
        return input.equals(codeAt(secret, step)) || input.equals(codeAt(secret, step - 1));
    }

    private static String codeAt(String secret, long counter) {
        try {
            byte[] key = Base64.getDecoder().decode(secret);
            byte[] data = ByteBuffer.allocate(8).putLong(counter).array();
            Mac mac = Mac.getInstance("HmacSHA1");
            mac.init(new SecretKeySpec(key, "HmacSHA1"));
            byte[] hash = mac.doFinal(data);
            // 动态截断：取末字节低 4 位作偏移，读 4 字节，去掉符号位
            int offset = hash[hash.length - 1] & 0x0F;
            int binary = ((hash[offset] & 0x7F) << 24)
                       | ((hash[offset + 1] & 0xFF) << 16)
                       | ((hash[offset + 2] & 0xFF) << 8)
                       | (hash[offset + 3] & 0xFF);
            return String.format("%06d", binary % 1_000_000);
        } catch (Exception e) {
            throw new IllegalStateException("生成动态码失败", e);
        }
    }
}
