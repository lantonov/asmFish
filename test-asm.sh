# 1. does the binary still behave like stock asmFish?
printf 'bench\nquit\n' | ./asmfish.exe

# 2. build a pristine baseline from master and compare
git worktree add ../asmfish-base master
cd ../asmfish-base
./fasmg.exe x86/fish.asm base.exe -e 100 -i "VERSION_OS='W'" -i "VERSION_POST='bmi2'"
printf 'bench\nquit\n' | ./base.exe
cd ../asmFish

# 3. confirm the wiring actually landed
grep -n "NNUE" x86/fish.asm
grep -n "NNUE_StackPush\|NNUE_FillDirties" x86/Move_Do.asm
grep -n "NNUE_StackPop" x86/Move_Undo.asm
grep -n "nnueStack\|nnueCtx" x86/Structs.asm
grep -n "NNUE_Weights\|NNUE_MainStack" x86/MainBss.asm

# 4. list every NNUE call site vs every NNUE definition
grep -n "call.*NNUE_" x86/NNUE_*.asm x86/Move_Do.asm x86/Move_Undo.asm
grep -n "^NNUE_[A-Za-z]*:" x86/NNUE_*.asm