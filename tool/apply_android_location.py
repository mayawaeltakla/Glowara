#!/usr/bin/env python3
"""يضيف إذن الموقع التقريبي فقط (ACCESS_COARSE_LOCATION) إلى android المولَّد.

لبطاقة «الصلاة القادمة» في الرئيسية. لا إذن موقع دقيق ولا موقع في الخلفية.
آمن عند التكرار، وينتهي بخطأ واضح إن لم يجد ملف المانيفست.
"""
import sys
from pathlib import Path

manifest = Path('android/app/src/main/AndroidManifest.xml')
if not manifest.exists():
    sys.exit('android manifest not found')

text = manifest.read_text(encoding='utf-8')
perm = 'android.permission.ACCESS_COARSE_LOCATION'
if perm not in text:
    start = text.index('<manifest')
    end = text.index('>', start) + 1
    text = text[:end] + f'\n    <uses-permission android:name="{perm}" />' + text[end:]
    manifest.write_text(text, encoding='utf-8')
print('location permission ok')
