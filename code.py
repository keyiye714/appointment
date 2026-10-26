# -*- coding: utf-8 -*-
"""按后端 TotpUtil 的算法算 6 位动态码。用法: python code.py <base64密钥> [unix时间]
和后端唯一的区别是这里只算当前时间片，不做 ±1 步容错。
"""
import base64, hashlib, hmac, struct, sys, time

STEP = 60


def code(secret, at=None):
    t = int(time.time() if at is None else at)
    h = hmac.new(base64.b64decode(secret), struct.pack('>Q', t // STEP), hashlib.sha1).digest()
    off = h[-1] & 0x0F
    val = struct.unpack('>I', h[off:off + 4])[0] & 0x7FFFFFFF
    return '%06d' % (val % 1000000)


if __name__ == '__main__':
    print(code(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None))
