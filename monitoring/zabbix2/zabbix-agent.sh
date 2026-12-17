#!/bin/bash

# 1. Создание пользователя и настройка прав (из лекции)
useradd $1 -s /bin/bash -d /home/$1
mkdir -p /home/$1
chown -R $1:$1 /home/$1
echo "$1 ALL=(ALL:ALL) NOPASSWD: ALL" >> /etc/sudoers
usermod --password $(openssl passwd -6 $2) root
usermod --password $(openssl passwd -6 $2) $1

# 2. Настройка файла /etc/hosts (из лекции)
rm -Rf /etc/hosts
echo "127.0.0.1 localhost.localdomain localhost" >> /etc/hosts
echo "$5 $4.localdomain $4" >> /etc/hosts

# 3. Установка Zabbix Agent 2 (под Zabbix 8 и Ubuntu 20.04)
wget -q https://zabbix.com
dpkg -i zabbix-release_latest_8.0+ubuntu20.04_all.deb && apt-get update && apt-get install -y zabbix-agent2 python3

# 4. Настройка агента для автообнаружения сервером
sed -i "s/^Server=127.0.0.1/Server=127.0.0.1,$6/" /etc/zabbix/zabbix_agent2.conf
sed -i "s/^ServerActive=127.0.0.1/ServerActive=$6/" /etc/zabbix/zabbix_agent2.conf
sed -i "s/^Hostname=Zabbix server/Hostname=$4/" /etc/zabbix/zabbix_agent2.conf
sed -i "s/^# Timeout=3/Timeout=10/" /etc/zabbix/zabbix_agent2.conf

# 5. Создание всех твоих пользовательских скриптов
mkdir -p /etc/zabbix/scripts

# 5.1 Доработанный Python-скрипт (ping, simple_print, ФИО, дата)
cat << 'EOF' > /etc/zabbix/scripts/test_user_parameter.py
#!/usr/bin/env python3
import sys
import os
import re
from datetime import datetime

if len(sys.argv) < 2:
    print("Ошибка: не передан аргумент")
    sys.exit()

if sys.argv[1] == '-ping':
    result = os.popen("ping -c 1 -W 2 " + sys.argv[2]).read()
    result = re.findall(r"time=(.*) ms", result)
    print(result[0] if result else 0)
elif sys.argv[1] == '-simple_print':
    print(sys.argv[2])
elif sys.argv[1] == '1':
    print("Федоренчик Александр Леонидович")
elif sys.argv[1] == '2':
    print(datetime.now().strftime("%d.%m.%Y"))
else:
    print(f"Unknown input: {sys.argv[1]}")
EOF

# 5.2 Твой Bash-скрипт (ФИО и дата)
cat << 'EOF' > /etc/zabbix/scripts/test_user_parameter.sh
#!/bin/bash
if [ "$1" == "1" ]; then
    echo "Федоренчик Александр Леонидович"
elif [ "$1" == "2" ]; then
    date +"%d.%m.%Y"
else
    echo "Неверный запрос в консоль."
fi
EOF

# 5.3 Скрипт подсчёта SSH-сессий
cat << 'EOF' > /etc/zabbix/scripts/ssh_sessions.sh
#!/bin/bash
who | grep -c "pts/"
EOF

# 5.4 Скрипт случайных чисел на Python
cat << 'EOF' > /etc/zabbix/scripts/random_metric.py
#!/usr/bin/env python3
import random
print(random.randint(1, 100))
EOF

chmod +x /etc/zabbix/scripts/*

# 6. Подключение всех твоих UserParameter (точные ключи из твоего конфига)
cat << 'EOF' > /etc/zabbix/zabbix_agent2.d/test_user_parameter.conf
UserParameter=custom_py_ping[*],python3 /etc/zabbix/scripts/test_user_parameter.py -ping $1
UserParameter=custom_py_print[*],python3 /etc/zabbix/scripts/test_user_parameter.py -simple_print $1
UserParameter=custom_py_script[*],python3 /etc/zabbix/scripts/test_user_parameter.py $1 $2
UserParameter=custom_user_info[*],/etc/zabbix/scripts/test_user_parameter.sh $1 $2
UserParameter=custom.ssh.sessions,/etc/zabbix/scripts/ssh_sessions.sh
UserParameter=custom.python.random,python3 /etc/zabbix/scripts/random_metric.py
EOF

# 7. Перезапуск агента и добавление в автозагрузку
systemctl restart zabbix-agent2 && systemctl enable zabbix-agent2
