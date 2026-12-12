-- عدّادات يومية فقط للحدّ من الاستهلاك. لا نصوص ولا بيانات مستخدمات.
CREATE TABLE IF NOT EXISTS usage (
  day TEXT NOT NULL,
  key TEXT NOT NULL,
  n   INTEGER NOT NULL,
  PRIMARY KEY (day, key)
);
