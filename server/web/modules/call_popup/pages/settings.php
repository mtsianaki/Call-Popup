<?php
function cpPageSettings()
{
    $message='';
    $newDeploymentKey='';
    if($_SERVER['REQUEST_METHOD']==='POST') {
        if(!cpCsrfValid()) $message=cpFlash('درخواست منقضی یا نامعتبر است؛ صفحه را تازه‌سازی کنید.','err');
        elseif(cpPost('action')==='save') {
            $prefix=cpPost('busy_queue_prefix');
            if($prefix==='' || !preg_match('/^[A-Za-z0-9_-]{1,8}$/',$prefix)) $message=cpFlash('پیشوند صف باید از ۱ تا ۸ حرف یا عدد باشد.','err');
            else {
                cpSetSetting('busy_queue_prefix',$prefix);
                cpSetSetting('events_enabled',cpBool('events_enabled')?'1':'0');
                $message=cpFlash('تنظیمات ذخیره شد.');
            }
        } elseif(cpPost('action')==='deployment_key') {
            $oldHash=cpSetting('deployment_key_hash','');
            $newDeploymentKey=bin2hex(random_bytes(32));
            $db=cpDb();
            $db->exec('BEGIN IMMEDIATE');
            try {
                if(!cpSetSetting('deployment_key_hash',hash('sha256',$newDeploymentKey))) throw new RuntimeException('setting_failed');
                if($oldHash!=='' && !$db->exec('DELETE FROM device_deployment_tokens')) throw new RuntimeException('token_revoke_failed');
                if(!$db->exec('COMMIT')) throw new RuntimeException('commit_failed');
            } catch(Exception $e) {
                $db->exec('ROLLBACK');
                $newDeploymentKey='';
                $message=cpFlash('به‌روزرسانی کلید استقرار ناموفق بود؛ تغییری اعمال نشد.','err');
            }
            if($newDeploymentKey!=='' && $oldHash!=='') {
                $message=cpFlash('کلید استقرار عوض شد؛ کلیدهای کلاینتی که با استقرار مرکزی ساخته شده بودند باطل شدند. بعد از ساخت دوباره، اسکریپت را روی کامپیوترها اجرا کنید.','warn');
            } elseif($newDeploymentKey!=='') {
                $message=cpFlash('کلید استقرار ساخته شد. آن را همین حالا کپی کنید؛ پنل دوباره مقدار آن را نشان نمی‌دهد.');
            }
        }
    }
    $prefix=cpSetting('busy_queue_prefix','9');
    $events=cpSetting('events_enabled','1')==='1';
    $body=$message.'<div class="cp-form"><form method="post">'.cpCsrfField().'<input type="hidden" name="action" value="save"><div class="cp-row"><div class="cp-field"><label>پیشوند صف Busy Assistant</label><input class="cp-ltr" type="text" name="busy_queue_prefix" maxlength="8" value="'.cpH($prefix).'" required><div class="cp-muted">در نسخهٔ همراه Busy Assistant، مقدار پیش‌فرض 9 است و نام صف از پیشوند و داخلی ساخته می‌شود.</div></div><div class="cp-field"><label><input type="checkbox" name="events_enabled" '.($events?'checked':'').'> ارسال اعلان‌ها فعال باشد</label></div></div><button class="cp-btn good" type="submit">ذخیره</button></form></div>';
    if($newDeploymentKey!=='') {
        $body.='<div class="cp-form cp-warn"><b>کلید استقرار مرکزی — فقط همین‌بار نمایش داده می‌شود</b><p>این کلید را در اسکریپت WinRM وارد می‌کنید. کلید فقط به‌صورت هش روی Issabel ذخیره می‌شود و به کلاینت‌ها منتقل نمی‌شود.</p><input class="cp-ltr" type="text" readonly value="'.cpH($newDeploymentKey).'" onclick="this.select()"></div>';
    }
    $hasDeploymentKey=cpSetting('deployment_key_hash','')!=='';
    $buttonLabel=$hasDeploymentKey?'تعویض کلید استقرار':'ساخت کلید استقرار';
    $confirm=$hasDeploymentKey?' onsubmit="return confirm(\'تعویض کلید، توکن‌های استقرار مرکزی قبلی را باطل می‌کند. ادامه می‌دهید؟\')"':'';
    $body.='<div class="cp-card"><h3>اتصال برنامهٔ ویندوزی</h3><p>کلید استقرار برای اسکریپتی است که از کامپیوتر مدیریت شما با WinRM اجرا می‌شود. کلیدهای اختصاصی کلاینت برای هر کامپیوتر جدا هستند و کلید استقرار روی آن‌ها نصب نمی‌شود.</p><form method="post"'.$confirm.'>'.cpCsrfField().'<input type="hidden" name="action" value="deployment_key"><button class="cp-btn '.($hasDeploymentKey?'secondary':'good').'" type="submit">'.$buttonLabel.'</button></form><p class="cp-muted">فهرست مقصد از کامپیوترهای فعال ثبت‌شده در صفحهٔ «کامپیوترها» ساخته می‌شود. نمونهٔ مستنداتی API: <code class="cp-ltr">https://198.51.100.44/modules/call_popup/api/</code>؛ آدرس واقعی Issabel را جایگزین کنید.</p></div>';
    return cpLayout('تنظیمات',$body,'settings');
}
?>
