<?php
require_once __DIR__.'/_common.php';
if ($_SERVER['REQUEST_METHOD']!=='POST') cpApiReply(405,array('error'=>'method_not_allowed'));
$device=cpApiDevice();
$body=json_decode(file_get_contents('php://input'),true);
$id=is_array($body)&&isset($body['id'])?(int)$body['id']:0;
if($id<1) cpApiReply(400,array('error'=>'invalid_event_id'));
$st=cpApiDb()->prepare('SELECT 1 FROM call_events WHERE id=:id AND extension=:extension LIMIT 1');
$st->bindValue(':id',$id,SQLITE3_INTEGER); $st->bindValue(':extension',$device['extension'],SQLITE3_TEXT);
if(!$st->execute()->fetchArray(SQLITE3_NUM)) cpApiReply(404,array('error'=>'event_not_found'));
$up=cpApiDb()->prepare("UPDATE devices SET last_ack_id=MAX(last_ack_id,:id),last_seen_at=datetime('now') WHERE id=:device");
$up->bindValue(':id',$id,SQLITE3_INTEGER); $up->bindValue(':device',(int)$device['id'],SQLITE3_INTEGER); $up->execute();
cpApiReply(200,array('ok'=>true,'id'=>$id));
?>
