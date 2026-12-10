t app test uvc 1
sleep 12000
writel 0x42544b8 0x0
t ipc rpc clnt exec2 'sh /tmp/SD0/ipcam.sh'
