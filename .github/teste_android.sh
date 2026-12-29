#!/usr/bin/env bash
# Roda no GitHub: abre o APK de teste num Android virtual e confere abrir, tocar, andar, atacar e voltar.
# As linhas ::notice:: aparecem na página da execução.
A="$ANDROID_HOME"; M=$(ls -d "$A"/cmdline-tools/*/bin | tail -1); PKG=io.github.lauredo.guaxinins
export PATH="$A/platform-tools:$A/emulator:$M:$PATH"
diga() { echo "::notice::$*"; }
FALHOU=0; ruim() { echo "::error::$*"; FALHOU=1; }
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm.rules >/dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
yes | sdkmanager --licenses >/dev/null 2>&1
export ANDROID_AVD_HOME="$HOME/.android/avd"; mkdir -p "$ANDROID_AVD_HOME"   # sem isto, criar e abrir olham pastas diferentes
sdkmanager emulator platform-tools "system-images;android-34;google_apis;x86_64" >sdk.log 2>&1 || diga "sdk: $(tail -3 sdk.log | tr '\n' ' ')"
echo no | avdmanager create avd -n t -k "system-images;android-34;google_apis;x86_64" -d pixel_6 >avd.log 2>&1 || diga "avd: $(tail -3 avd.log | tr '\n' ' ')"
adb start-server >/dev/null 2>&1
emulator -avd t -no-window -gpu "${GPU:-swiftshader_indirect}" $([ "$MOTOR" = opengl ] && echo "-feature -Vulkan,-GLDirectMem") -no-audio -no-boot-anim -no-snapshot -no-metrics -memory 4096 -cores 4 >emu.log 2>&1 &
EMU=$!; LIGOU=
for _ in $(seq 1 120); do
  [ "$(timeout 5 adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && LIGOU=1 && break
  kill -0 $EMU 2>/dev/null || break
  sleep 4
done
[ -n "$LIGOU" ] || { echo "::error::o Android virtual não ligou"; diga "emulador: $(tail -8 emu.log | cut -c1-200 | tr '\n' ' ')"; diga "$(ls -l /dev/kvm; df -h / | tail -1; ls "$ANDROID_AVD_HOME"; adb devices | tr '\n' ' ')"; exit 1; }
adb shell wm size 540x1200; adb shell wm density 210; adb shell settings put global hide_error_dialogs 1; adb shell settings put secure immersive_mode_confirmations confirmed   # tela pequena: aqui quem desenha é o processador
foto() { adb exec-out screencap -p > "tela_$1.png"; }
adb install -g teste.apk || { echo "::error::não instalou"; exit 1; }
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null
ult() { adb logcat -d -s godot:V | grep RELATO | tail -1; }
campo() { ult | grep -o "$1=([^)]*)" | tr -dc '0-9. ,-' | tr ',' ' ' | awk '{printf "%d %d", $1, $2}'; }
espera() { for _ in $(seq 1 "$2"); do ult | grep -q "$1" && return 0; sleep 2; done; return 1; }
registro() {   # o que o jogo e o Android disseram, em poucas linhas
  adb logcat -d -s godot:V | cut -c20-260 | awk '{l=$0; sub(/^[^:]*: */,"",l); if(!(l in v)){v[l]=1; print l}}' > reg.txt
  diga "registro (começo): $(head -14 reg.txt | tr '\n' '~')"; diga "registro (fim): $(tail -12 reg.txt | tr '\n' '~')"
  diga "relatos: $(adb logcat -d -s godot:V | grep -c RELATO); vivo: $(adb shell pidof $PKG); $(adb logcat -d | grep -E 'FATAL|SIGSEGV|SIGABRT|ANR in|lowmemorykiller|backtrace' | head -4 | cut -c1-200 | tr '\n' '~')"
}
espera "entrada=true" 240 || { ruim "não chegou na escolha de entrada"; registro; foto travado; exit 1; }
diga "abriu: $(ult | sed 's/.*RELATO//')"; foto entrada
adb shell input tap $(campo porta)
espera "entrada=false" 30 || ruim "tocar no número não entrou"
sleep 4; ANTES=$(campo pos); read -r X Y <<<"$(campo alavanca)"; read -r AX AY <<<"$(campo golpe)"
adb shell input swipe $X $Y $((X-120)) $((Y+20)) 5000
for _ in $(seq 1 15); do DEPOIS=$(campo pos); [ "$ANTES" != "$DEPOIS" ] && break; sleep 2; done   # um relato pode demorar vários segundos
[ "$ANTES" != "$DEPOIS" ] && diga "alavanca: de ($ANTES) para ($DEPOIS)" || ruim "a alavanca não andou ($ANTES)"
adb shell input keyevent 4; espera "menu=true" 15 && diga "botão voltar abre a pausa" || ruim "o botão voltar não abriu a pausa"
adb shell input keyevent 4; espera "menu=false" 15 || ruim "o botão voltar não fechou a pausa"
# aqui o jogo roda a 1 ou 2 quadros por segundo: o dedo precisa ficar bastante tempo
adb shell input swipe $AX $AY $AX $AY 25000 & DEDO=$!; espera "ataque=true" 11 && diga "ataque respondeu ao toque" || ruim "o ataque não respondeu"; foto partida; wait $DEDO
diga "no fim: $(ult | sed 's/.*RELATO//')"
diga "vídeo: $(adb logcat -d -s godot:V | grep -A6 -E "linking failed|compilation failed" | cut -c42-240 | awk '!v[$0]++' | head -14 | tr '\n' '~')"
E=$(adb logcat -d -s godot:V | grep -E "SCRIPT ERROR|ERROR:" | sort | uniq -c | sort -rn | head -5 | cut -c1-220 | tr '\n' ' '); [ -n "$E" ] && echo "::warning::erros no registro: $E"
[ $FALHOU = 0 ] || registro
exit $FALHOU
