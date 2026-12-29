"""أدوات مشتركة للتحقق من بصمة شهادة توقيع Glowara (SHA-256).

تُستعمل من ``apply_signing.py`` (قبل التوقيع) ومن ``verify_apk_certs.py`` (بعد
البناء) كي يكون منطق الصيغة والمقارنة في مكان واحد. لا تُطبع هنا أي كلمات مرور
ولا مفاتيح؛ البصمة معلومة عامة.
"""
import re

# بصمة المفتاح الذي نُشر في المستودع العام. مرفوضة دائمًا في وضع الإصدار.
EXPOSED_SHA256 = (
    '75:ED:C7:BF:2B:8F:41:84:4F:82:AF:CF:BE:B9:80:09:09:E3:20:A7:8F:A0:C6:FF:5C:52:70:FF:E1:A3:0F:05'
)

# يقبل بادئة اختيارية كما يطبعها keytool («SHA256: ...») ثم إما 64 خانة hex
# متواصلة أو 32 زوجًا مفصولة بنقطتين. لا يُقبل خليط ولا فواصل في أماكن أخرى.
_PREFIX = r'(?:SHA-?256\s*[:=]?\s*)?'
_COLON_FORM = re.compile(r'^' + _PREFIX + r'([0-9A-F]{2}(?::[0-9A-F]{2}){31})$', re.IGNORECASE)
_PLAIN_FORM = re.compile(r'^' + _PREFIX + r'([0-9A-F]{64})$', re.IGNORECASE)


class FingerprintError(ValueError):
    """قيمة بصمة غير صالحة. الرسالة لا تتضمن القيمة المُدخلة."""


def normalize_sha256(value):
    """يعيد البصمة بصيغة قياسية: 32 زوجًا hex كبيرة مفصولة بنقطتين.

    يرفع ``FingerprintError`` للقيمة الفارغة أو غير الصالحة دون تكرار القيمة في
    الرسالة (قد تكون سرًّا وُضع بالخطأ في الخانة).
    """
    if value is None or not str(value).strip():
        raise FingerprintError('fingerprint is empty')
    text = str(value).strip()
    match = _COLON_FORM.match(text) or _PLAIN_FORM.match(text)
    if not match:
        raise FingerprintError(
            'not a valid SHA-256 fingerprint (expected 64 hex digits, '
            'optionally as 32 colon-separated pairs)')
    digits = match.group(1).replace(':', '').upper()
    return ':'.join(digits[i:i + 2] for i in range(0, 64, 2))


def require_expected(value):
    """يتحقق من البصمة المعتمدة ويعيدها قياسية.

    ترفض الفارغ وغير الصالح، وترفض أن تكون هي البصمة المكشوفة (وإلا فقد المطابقة
    معناها).
    """
    expected = normalize_sha256(value)
    if expected == EXPOSED_SHA256:
        raise FingerprintError('the expected fingerprint is the publicly exposed key')
    return expected
