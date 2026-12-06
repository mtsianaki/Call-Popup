# نصب ویندوزی با Setup.exe

## پیش‌نیاز

- Windows 10 یا جدیدتر و .NET Framework 4.8.1.
- برای نصب سرویس، نصب‌کننده را با **Run as administrator** اجرا کنید. حساب باید Administrator محلی همین کامپیوتر باشد؛ Domain Admin لازم نیست.
- Issabel باید در دسترس HTTPS ویندوز باشد و IP هر کامپیوتر در پنل به همان داخلی تخصیص داده شده باشد.

## ۱. ساخت کلید دستگاه در Issabel

در پنل Issabel وارد **Call Popup → کامپیوترها** شوید.

- برای کامپیوتر جدید، کامپیوتر را به داخلی تخصیص دهید و کلید اتصال را همان لحظه کپی کنید.
- برای کامپیوتر ثبت‌شده، **تعویض کلید** را بزنید و کلید تازه را کپی کنید. کلید قبلی همان دستگاه دیگر معتبر نخواهد بود.
- کلید هر دستگاه را فقط در Setup همان کامپیوتر وارد کنید. کلید استقرار مرکزی صفحهٔ تنظیمات برای Setup لازم نیست.

اطلاعات باید با مقصد تطبیق داشته باشد. در مثال مستنداتی، کامپیوتر `203.0.113.150` به داخلی چهاررقمی `4100` تخصیص دارد. این IPها از بازه‌های رزروشدهٔ مستندات هستند و باید با آدرس‌ها و داخلی‌های واقعی محیط خودتان جایگزین شوند.

## ۲. اجرای نصب‌کننده

فایل [`CallPopup-Setup-v2.4.0.exe`](https://github.com/mtsianaki/Call-Popup/releases/download/v2.4.0/CallPopup-Setup-v2.4.0.exe) را از **GitHub → Releases** در پوشهٔ Downloads بگیرید. در PowerShell معمولیِ همان کاربر اجرا کنید:

```powershell
$ErrorActionPreference = 'Stop'
$setup = Join-Path $env:USERPROFILE 'Downloads\CallPopup-Setup-v2.4.0.exe'
if (-not (Test-Path -LiteralPath $setup -PathType Leaf)) {
    throw "فایل نصب پیدا نشد: $setup"
}
Start-Process -FilePath $setup -Verb RunAs
```

در پنجرهٔ نصب، **Next** را بزنید. در صفحهٔ اتصال وارد کنید:

| فیلد | مقدار نمونه |
| --- | --- |
| HTTPS API base URL | `https://198.51.100.44/modules/call_popup/api/` |
| Assigned extension | داخلی ثبت‌شده برای همین IP، مثلاً `4100` |
| Device key | کلید ۶۴ کاراکتری ساخته‌شده برای همین کامپیوتر |

بعد **Next → Install → Finish** را بزنید. Setup ابتدا آدرس، کلید، داخلی و IP را با Issabel تطبیق می‌دهد؛ سپس فایل‌ها را نصب می‌کند، کلید را با DPAPI ویندوز محافظت می‌کند، سرویس خودکار را ایجاد و اجرا می‌کند و برنامهٔ سینی را باز می‌کند. سرور Issabel باید ابتدا به نسخهٔ همین بسته ارتقا داده شده باشد.

اگر در حال ارتقای کامپیوتری هستید که قبلاً با نصب گروهی مرکزی تنظیم شده، می‌توانید فیلد Device key را خالی بگذارید تا تنظیمات قبلی حفظ شود. برای جایگزینی کلید یا تغییر تخصیص، کلید جدید را از Issabel بگیرید و فیلدها را پر کنید.

## ۳. تأیید نصب

سرویس باید حداکثر ظرف یک دقیقه در پنل، در صفحهٔ **کامپیوترها** گزارش شود. بررسی محلی:

```powershell
Get-Service -Name FarzinCallPopupService
sc.exe qc FarzinCallPopupService
```

سرویس وضعیت را حتی پیش از ورود کاربر می‌فرستد. برای دیدن پنجرهٔ تماس، برنامهٔ سینی باید در نشست کاربر اجرا باشد. Setup آن را اجرا می‌کند و برای ورودهای بعدی نیز اجرای خودکار را ثبت می‌کند.

## نصب‌کنندهٔ Setup.exe را از سورس بسازید

روی ویندوز مدیریتی، Visual Studio Build Tools با workload مربوط به .NET Desktop، Developer Pack مربوط به .NET Framework 4.8.1 و Inno Setup 6 را نصب کنید. سپس PowerShell را در ریشهٔ پروژه باز کنید:

```powershell
$ErrorActionPreference = 'Stop'
Set-Location 'C:\Install\CallPopup-Issabel-v2.4'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\build-release.ps1'
Test-Path '.\release\CallPopup-Setup-v2.4.0.exe'
```

فایل خروجی در `release` ساخته می‌شود. در گیت‌هاب نیز با push کردن tag نسخه، workflow همین نصب‌کننده را می‌سازد و به Release متصل می‌کند؛ راهنما: [انتشار در GitHub](PUBLISH-GITHUB.fa.md).

## نصب مرکزی WinRM

برای سازمان‌هایی که نصب از راه دور را ترجیح می‌دهند، اسکریپت `deployment\Deploy-CallPopup.ps1` همچنان در بسته هست. ابتدا سورس را روی سیستم مدیریتی استخراج کنید و `build-windows.ps1` را اجرا کنید. سپس بازهٔ دقیق IP را پیش‌نمایش بگیرید و برای نصب فقط مقصدهایی را انتخاب کنید که مجوز WinRM دارند.

نصب‌کنندهٔ Setup.exe برای هر کامپیوتر محلی اجرا می‌شود و به WinRM نیاز ندارد.

## حذف برنامه

از **Settings → Apps → Installed apps**، مورد **Farzin Call Popup** را Uninstall کنید. حذف‌کننده سرویس، اجرای خودکار و تنظیمات دستگاه را پاک می‌کند؛ رکورد تخصیص کامپیوتر در Issabel باقی می‌ماند.
