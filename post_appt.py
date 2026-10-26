# -*- coding: utf-8 -*-
"""以访客身份调 /api/appointments/apply 造一条预约。
Git Bash 里 curl -d 会把中文按 GBK 编码发出去，后端报 Invalid UTF-8，所以走 Python。
用法: python post_appt.py <token> <hostUsername> <楼栋> <房间> <areaId> <日期> <开始> <结束> <事由>
"""
import json
import sys
import urllib.error
import urllib.request

BASE = 'http://localhost:8080'


def post(path, token, payload):
    data = json.dumps(payload, ensure_ascii=False).encode('utf-8')
    req = urllib.request.Request(BASE + path, data=data, method='POST',
                                 headers={'Content-Type': 'application/json',
                                          'Authorization': token})
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, r.read().decode('utf-8')
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode('utf-8')


if __name__ == '__main__':
    a = sys.argv[1:]
    print(post('/api/appointments/apply', a[0], {
        'hostUsername': a[1], 'dormBuilding': a[2], 'dormRoom': a[3],
        'areaId': int(a[4]), 'visitDate': a[5],
        'visitTimeStart': a[6], 'visitTimeEnd': a[7], 'visitReason': a[8],
    }))
