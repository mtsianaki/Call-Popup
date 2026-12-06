<?php
require_once __DIR__.'/_common.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') cpApiReply(405,array('error'=>'method_not_allowed'));
$https = !empty($_SERVER['HTTPS']) && strtolower((string)$_SERVER['HTTPS']) !== 'off';
if (!$https) cpApiReply(400,array('error'=>'https_required'));

$raw=file_get_contents('php://input');
if (strlen($raw)>4096) cpApiReply(413,array('error'=>'request_too_large'));
$body=json_decode($raw,true);
if (!is_array($body) || !isset($body['computer_name']) || !is_string($body['computer_name']) ||
    !isset($body['extension']) || !is_string($body['extension']) || !isset($body['ui_running']) || !is_bool($body['ui_running'])) {
    cpApiReply(400,array('error'=>'invalid_heartbeat'));
}

$computer=trim(substr($body['computer_name'],0,100));
$extension=trim($body['extension']);
$version=isset($body['version']) && is_string($body['version']) ? trim(substr($body['version'],0,40)) : '';
$error=isset($body['last_error']) && is_string($body['last_error']) ? trim(substr($body['last_error'],0,200)) : '';
if ($computer==='' || $extension==='' || strlen($extension)>64) cpApiReply(400,array('error'=>'invalid_heartbeat'));

$device=cpApiDevice('service');
if (!hash_equals((string)$device['extension'],$extension)) cpApiReply(409,array('error'=>'extension_mismatch'));

$st=cpApiDb()->prepare("UPDATE devices SET service_seen_at=datetime('now'),service_computer_name=:computer,service_version=:version,service_ui_running=:ui,service_error=:error WHERE id=:id");
$st->bindValue(':computer',$computer,SQLITE3_TEXT);
$st->bindValue(':version',$version,SQLITE3_TEXT);
$st->bindValue(':ui',$body['ui_running'] ? 1 : 0,SQLITE3_INTEGER);
$st->bindValue(':error',$error,SQLITE3_TEXT);
$st->bindValue(':id',(int)$device['id'],SQLITE3_INTEGER);
if (!$st->execute()) cpApiReply(500,array('error'=>'heartbeat_store_failed'));
cpApiReply(200,array('ok'=>true,'server_time'=>gmdate('Y-m-d H:i:s')));
?>
