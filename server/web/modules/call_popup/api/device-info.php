<?php
require_once __DIR__.'/_common.php';

if ($_SERVER['REQUEST_METHOD'] !== 'GET') cpApiReply(405,array('error'=>'method_not_allowed'));
$device=cpApiDevice('validate');
cpApiReply(200,array(
    'ok'=>true,
    'extension'=>(string)$device['extension'],
    'computer_name'=>(string)$device['computer_name'],
    'ip_address'=>(string)$device['ip_address']
));
?>
