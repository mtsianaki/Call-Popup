<?php
function cpPageQueues()
{
    $db=cpDb(); $message='';
    if ($_SERVER['REQUEST_METHOD']==='POST') {
        if (!cpCsrfValid()) $message=cpFlash('درخواست منقضی یا نامعتبر است؛ صفحه را تازه‌سازی کنید.','err');
        elseif (cpPost('action')==='save_queue') {
            $queue=cpPost('queue_name');
            $label=cpLimitText(cpPost('display_name'),100);
            $type=cpPost('queue_type','auto');
            if(!in_array($type,array('auto','issabel','busy_assistant'),true)) $type='auto';
            $target=cpPost('target_extension');
            if($target!=='') {
                $valid=$db->prepare('SELECT 1 FROM extensions WHERE extension=:ext AND present=1 LIMIT 1');
                $valid->bindValue(':ext',$target,SQLITE3_TEXT);
                if(!$valid->execute()->fetchArray(SQLITE3_NUM)) $target='';
            }
            $enabled=cpBool('enabled');
            $st=$db->prepare('UPDATE queues SET display_name=:label,queue_type=:type,target_extension=:target,enabled=:enabled WHERE queue_name=:queue');
            $st->bindValue(':label',$label,SQLITE3_TEXT); $st->bindValue(':type',$type,SQLITE3_TEXT); $st->bindValue(':target',$target,SQLITE3_TEXT); $st->bindValue(':enabled',$enabled,SQLITE3_INTEGER); $st->bindValue(':queue',$queue,SQLITE3_TEXT); $st->execute();
            $message=cpFlash($db->changes()?'تنظیمات صف ذخیره شد.':'صف پیدا نشد یا تغییری اعمال نشد.');
        }
    }
    $prefix=cpSetting('busy_queue_prefix','9');
    $body=$message.'<div class="cp-card"><b>صف بیزی اسیستانت:</b> الگوی پیش‌فرض <span class="cp-ltr">'.cpH($prefix).' + داخلی</span> است. صف‌های عادی Issabel به اعضای خود صف اعلان می‌دهند. در صورت نام‌گذاری ویژه، نوع هر صف را می‌توانید دستی مشخص کنید.</div>';
    $extOptions='<option value="">از نام صف استفاده شود</option>';
    $extRows=$db->query('SELECT extension,display_name,pbx_name FROM extensions WHERE present=1 ORDER BY extension');
    while($e=$extRows->fetchArray(SQLITE3_ASSOC)) $extOptions.='<option value="'.cpH($e['extension']).'">'.cpH($e['extension'].' — '.($e['display_name']?:$e['pbx_name'])).'</option>';
    $body.='<table class="cp-table"><tr><th>نام صف</th><th>نوع تشخیص</th><th>داخلی مقصد صف Busy Assistant</th><th>نام نمایشی</th><th>اعضای شناسایی‌شده</th><th>اعلان</th><th>عملیات</th></tr>';
    $rs=$db->query('SELECT queue_name,display_name,queue_type,target_extension,enabled FROM queues ORDER BY queue_name');
    while($q=$rs->fetchArray(SQLITE3_ASSOC)) {
        $members=$db->prepare('SELECT qm.extension,COALESCE(NULLIF(e.display_name,\'\'),NULLIF(e.pbx_name,\'\'),qm.extension) AS label FROM queue_members qm LEFT JOIN extensions e ON e.extension=qm.extension WHERE qm.queue_name=:queue ORDER BY qm.extension');
        $members->bindValue(':queue',$q['queue_name'],SQLITE3_TEXT); $mres=$members->execute(); $memberNames=array();
        while($m=$mres->fetchArray(SQLITE3_ASSOC)) $memberNames[]=cpH($m['extension'].' — '.$m['label']);
        $formId='q'.substr(hash('sha256',$q['queue_name']),0,10);
        $selectedType=$q['queue_type']?:'auto';
        $typeOptions='<option value="auto" '.($selectedType==='auto'?'selected':'').'>خودکار</option><option value="issabel" '.($selectedType==='issabel'?'selected':'').'>صف Issabel</option><option value="busy_assistant" '.($selectedType==='busy_assistant'?'selected':'').'>صف Busy Assistant</option>';
        $targetOptionsHtml=str_replace('value="'.cpH($q['target_extension']).'"','value="'.cpH($q['target_extension']).'" selected',$extOptions);
        $body.='<tr><td class="cp-ltr">'.cpH($q['queue_name']).'</td><td><select form="'.$formId.'" name="queue_type">'.$typeOptions.'</select></td><td><select form="'.$formId.'" name="target_extension">'.$targetOptionsHtml.'</select></td><td><input form="'.$formId.'" name="display_name" type="text" value="'.cpH($q['display_name']).'" maxlength="100"></td><td>'.($memberNames?implode('<br>',$memberNames):'<span class="cp-muted">هنوز عضو دریافت نشده</span>').'</td><td><input form="'.$formId.'" type="checkbox" name="enabled" '.((int)$q['enabled']?'checked':'').'></td><td><form id="'.$formId.'" method="post">'.cpCsrfField().'<input type="hidden" name="action" value="save_queue"><input type="hidden" name="queue_name" value="'.cpH($q['queue_name']).'"><button class="cp-btn good" type="submit">ذخیره</button></form></td></tr>';
    }
    $body.='</table><p class="cp-muted">صف‌ها پس از اتصال سرویس و دریافت رویدادهای AMI و QueueStatus در این فهرست ظاهر می‌شوند.</p>';
    return cpLayout('مدیریت صف‌ها',$body,'queues');
}
?>
