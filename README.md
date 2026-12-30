# Apagar tela

Script em PowerShell que apaga o monitor do notebook e **o mantém apagado**, sem desligar nem suspender a máquina.

## Por que existe

Meu notebook fica no quarto e eu não quero desligá-lo nem colocá-lo em modo de espera. Já deitado e com a luz apagada, mando o comando pelo celular e a tela apaga.

O problema: a tela acendia sozinha alguns minutos depois.

## Como descobri a causa

1. Os eventos `Kernel-Power 566` do Windows mostravam que a tela acordava por entrada de usuário (`UserInputHid`), mesmo sem ninguém tocar em nada.
2. Um registrador com a API Raw Input (`log-entrada-dispositivo.ps1`) anotou **qual dispositivo** mandou a entrada, sem gravar teclas.
3. O culpado: um sinal HID solto vindo do receptor USB do mouse sem fio (Logitech, `VID_046D PID_C534`, canal `Col02`), e não do canal do mouse.

## Como o script resolve

- Apaga a tela com `SC_MONITORPOWER`.
- Reduz temporariamente o tempo de desligar a tela para 1 minuto e restaura o valor original ao sair.
- Observa a última entrada (`GetLastInputInfo`). Se chegar um sinal e nada mais acontecer nos 4 segundos seguintes, considera um sinal solto e apaga de novo, quantas vezes for preciso.
- Se um segundo sinal chegar até 30 segundos depois de reapagar, entende que você está tentando voltar e encerra.
- Se vierem sinais seguidos, entende que você voltou e encerra.

Não precisa de administrador.

## Uso

```powershell
.\apagar-tela.ps1               # contagem de 30 s
.\apagar-tela.ps1 -Segundos 5
```

Se o PowerShell bloquear a execução:

```powershell
powershell -ExecutionPolicy Bypass -File .\apagar-tela.ps1
```

Para descobrir qual dispositivo está acordando a sua tela:

```powershell
powershell -ExecutionPolicy Bypass -File .\log-entrada-dispositivo.ps1 -Horas 3
```

## Limitações

- Um toque único na volta é tratado como sinal solto e a tela apaga de novo; um segundo toque em até 30 segundos encerra o script.
- Se o receptor mandar dois sinais em menos de 30 segundos, a tela fica acesa.
- Testado em um único notebook com Windows 11.
- Não sei por que o receptor envia esse sinal; o script contorna o efeito.
