DESIREDTEMPERATURE="${DESIREDTEMPERATURE:-65}"
MAXFANSPEED="${MAXFANSPEED:-40}"
MINFANSPEED="${MINFANSPEED:-15}"
FANSPEEDINCREMENT="${FANSPEEDINCREMENT:-3}"
DESIREDTEMPERATURETOLERANCE="${DESIREDTEMPERATURETOLERANCE:-3}"
WARNINGINCREMENT="${WARNINGINCREMENT:-30}"
REFRESHINTERVAL="${REFRESHINTERVAL:-4}"
CRITICALTEMP="${CRITICALTEMP:-75}"

FANSPEED=$(( (MAXFANSPEED + MINFANSPEED) / 2 ))
WARNING=0
HOST="${HOSTNAME:-$(hostname)}"

if (( DESIREDTEMPERATURE >= CRITICALTEMP )); then
    echo "The desired temperature is higher than the critical temperature"
    exit 1
fi
if (( MINFANSPEED >= MAXFANSPEED )); then
    echo "The min fanspeed is greater than the max"
    exit 1
fi

ipmitool raw 0x30 0x30 0x01 0x00

while true; do
    CURRENTMAX=$(sensors -u | awk '/input/ { if ($NF > max) max = $NF } END { printf "%d\n", max + 0 }')

    if (( CURRENTMAX > DESIREDTEMPERATURE + DESIREDTEMPERATURETOLERANCE )); then
        echo "Turning fans up"
        if (( CURRENTMAX > CRITICALTEMP )) && (( FANSPEED >= MAXFANSPEED - FANSPEEDINCREMENT )); then
            WARNING=$(( WARNING + 1 ))
            echo "Warning: Critical temperature of $CRITICALTEMP Reached"
            if (( WARNING >= WARNINGINCREMENT / REFRESHINTERVAL )); then
                echo "Sending ntfy ping"
                curl -d "$HOST is hitting a max temp of $CURRENTMAX" -H "X-Priority: 5" -H "Title:$HOST Temperature Warning" https://ntfy.nixium.dev/thermals
                FANSPEED=$(( FANSPEED + FANSPEEDINCREMENT * 3 ))
                echo "Increased critical fanspeed to $FANSPEED"
            fi
        elif (( FANSPEED + FANSPEEDINCREMENT <= MAXFANSPEED )); then
            FANSPEED=$(( FANSPEED + FANSPEEDINCREMENT ))
            WARNING=0
            echo "Increased fan speed to $FANSPEED"
        fi
    fi
    if (( CURRENTMAX < DESIREDTEMPERATURE - DESIREDTEMPERATURETOLERANCE )) && (( FANSPEED >= MINFANSPEED + FANSPEEDINCREMENT )); then
        FANSPEED=$(( FANSPEED - FANSPEEDINCREMENT ))
        WARNING=0
        echo "Decreased fanspeed to $FANSPEED"
    fi
    echo "Current temp: $CURRENTMAX"
    echo "Current Fan Speed: $FANSPEED"
    ipmitool raw 0x30 0x30 0x02 0xFF "0x$(printf '%X\n' "$FANSPEED")"
    sleep "$REFRESHINTERVAL"
done
