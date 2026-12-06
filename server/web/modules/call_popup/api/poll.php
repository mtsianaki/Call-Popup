<?php
require_once __DIR__.'/_common.php';
if ($_SERVER['REQUEST_METHOD']!=='GET') cpApiReply(405,array('error'=>'method_not_allowed'));
$device=cpApiDevice();
$enabled=cpApiDb()->querySingle("SELECT value FROM settings WHERE key='events_enabled'");
if ($enabled!=='1') cpApiReply(200,array('events'=>array(),'enabled'=>false));
$st=cpApiDb()->prepare("SELECT c.id,c.call_id,c.extension,c.status,c.caller_number,c.caller_name,c.queue_name,c.created_at,e.display_name AS extension_name,q.display_name AS queue_label FROM call_events c JOIN extensions e ON e.extension=c.extension LEFT JOIN queues q ON q.queue_name=c.queue_name WHERE c.extension=:extension AND c.id>:last_id AND c.created_at >= datetime('now','-10 minutes') ORDER BY c.id LIMIT 20");
$st->bindValue(':extension',$device['extension'],SQLITE3_TEXT);
$st->bindValue(':last_id',(int)$device['last_ack_id'],SQLITE3_INTEGER);
$rs=$st->execute(); $events=array();
while($r=$rs->fetchArray(SQLITE3_ASSOC)) {
    $events[]=array(
        'id'=>(int)$r['id'], 'call_id'=>$r['call_id'], 'extension'=>$r['extension'],
        'status'=>$r['status'], 'caller_number'=>$r['caller_number'], 'caller_name'=>$r['caller_name'],
        'queue_name'=>$r['queue_name'], 'queue_label'=>$r['queue_label']?:$r['queue_name'],
        'extension_name'=>$r['extension_name']?:$r['extension'], 'created_at'=>$r['created_at']
    );
}
cpApiReply(200,array('events'=>$events,'enabled'=>true,'extension'=>$device['extension']));
?>
