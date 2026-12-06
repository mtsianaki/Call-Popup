# نصب Call Popup روی Issabel

این راهنما فرض می‌کند فایل [`CallPopup-Issabel-v2.4.0.zip`](https://github.com/mtsianaki/Call-Popup/releases/download/v2.4.0/CallPopup-Issabel-v2.4.0.zip) را با WinSCP یا روش مورد تأیید شما در مسیر `/root` سرور Issabel کپی کرده‌اید و با کاربر `root` وارد شده‌اید.

## ۱. استخراج بسته

دستورها را روی خود Issabel اجرا کنید:

```bash
sudo -i
cd /root

if [ ! -f /root/CallPopup-Issabel-v2.4.0.zip ]; then
  echo 'فایل /root/CallPopup-Issabel-v2.4.0.zip پیدا نشد؛ ابتدا ZIP را به /root کپی کنید.'
  exit 1
fi

if ! command -v unzip >/dev/null 2>&1; then
  if command -v dnf >/dev/null 2>&1; then
    dnf install -y unzip
  else
    yum install -y unzip
  fi
fi

unzip -t /root/CallPopup-Issabel-v2.4.0.zip
unzip -o /root/CallPopup-Issabel-v2.4.0.zip -d /root
```

بعد از استخراج، این پوشه باید وجود داشته باشد:

```text
/root/CallPopup-Issabel-v2.4.0/server
```

## ۲. اجرای نصاب

```bash
cd /root/CallPopup-Issabel-v2.4.0/server
chmod 750 install.sh
bash ./install.sh
```

نصاب پیش‌نیازها را بررسی می‌کند، از فایل‌ها و پایگاه‌داده‌های مربوط نسخهٔ پشتیبان می‌گیرد، کاربر محدود AMI را با رمز تصادفی ایجاد می‌کند، ماژول را در منوی Issabel ثبت می‌کند و سرویس `call-popup.service` را راه می‌اندازد. اگر نصاب پیش‌نیازی را رد کرد، خطا را بررسی کنید و نصب را با اجبار ادامه ندهید.

## ۳. بررسی سرویس

```bash
systemctl is-active call-popup.service
systemctl status call-popup.service --no-pager -l
journalctl -u call-popup.service -n 50 --no-pager
asterisk -rx "manager show users"
```

در مرورگر، وارد پنل Issabel شوید و از منوی **Call Popup** ابتدا داخلی‌ها را همگام کنید. سپس نام کامپیوتر، IP، داخلی و فعال‌بودن اعلان را در صفحهٔ **کامپیوترها** ثبت کنید.

نشانی API ویندوز باید با گواهی HTTPS سرور معتبر باشد. نشانی زیر فقط نمونهٔ مستنداتی از بازهٔ رزروشده است؛ آن را با نشانی واقعی Issabel خودتان جایگزین کنید:

```text
https://198.51.100.44/modules/call_popup/api/
```

اگر گواهی برای IP صادر نشده است، از نام DNS موجود در گواهی استفاده کنید و مطمئن شوید کامپیوترهای ویندوز به HTTPS سرور دسترسی دارند.

## ارتقا

همین مراحل استخراج و اجرای `server/install.sh` را برای نسخهٔ جدید انجام دهید. نصاب از داده‌های قبلی نسخهٔ پشتیبان می‌گیرد و ساختار دیتابیس را به‌روزرسانی می‌کند.

## حذف

```bash
cd /root/CallPopup-Issabel-v2.4.0/server
bash ./uninstall.sh
```

برای حذف داده‌های ذخیره‌شده نیز:

```bash
cd /root/CallPopup-Issabel-v2.4.0/server
bash ./uninstall.sh remove-data
```

قبل از حذف داده‌ها مطمئن شوید به سابقهٔ اعلان‌ها نیاز ندارید.
