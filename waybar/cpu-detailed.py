#!/usr/bin/env python3



import json

import time

import os

import re

import sys

from pathlib import Path



class CPUMonitor:

    def __init__(self, hwmon_dir="/sys/class/hwmon", cpuinfo="/proc/cpuinfo"):

        self.hwmon_dir = Path(hwmon_dir)

        self.cpuinfo = Path(cpuinfo)

        self.is_5800x = self.detect_5800x()

        self.temp_cache = {"time": 0, "value": None}

        self.prev_stats = {}

        self.thread_count = os.sysconf("SC_NPROCESSORS_ONLN")



    def get_cpu_data(self):

        try:

            with open("/proc/stat", "r") as f:

                lines = f.readlines()

            current_stats = {}

            per_core_pct = []

            total_pct = 0.0

            for line in lines:

                if line.startswith("cpu"):

                    parts = line.split()

                    name = parts[0]

                    times = [int(x) for x in parts[1:8]]

                    current_stats[name] = times

                    if name in self.prev_stats:

                        prev_times = self.prev_stats[name]

                        total_diff = sum(times) - sum(prev_times)

                        idle_diff = (times[3] + times[4]) - (prev_times[3] + prev_times[4])

                        if total_diff > 0:

                            usage = 100 * (total_diff - idle_diff) / total_diff

                            if name == "cpu": total_pct = usage

                            else: per_core_pct.append(usage)

                    else:

                        if name != "cpu": per_core_pct.append(0.0)

            self.prev_stats = current_stats

            return total_pct, per_core_pct

        except: return 0.0, [0.0] * self.thread_count



    def get_temperature(self):
        """Temperatura da CPU em °C, ou None se não houver sensor conhecido."""
        current_time = time.time()
        if current_time - self.temp_cache["time"] > 2:
            self.temp_cache = {"time": current_time, "value": self.read_temperature()}
        return self.temp_cache["value"]

    def read_temperature(self):
        # k10temp é o sensor da AMD; coretemp, o da Intel.
        for driver in ("k10temp", "coretemp"):
            for hwmon in self.sensors():
                try:
                    if driver not in (hwmon / "name").read_text():
                        continue
                    temp_file = hwmon / "temp1_input"
                    if driver == "coretemp":
                        # O coretemp também tem um sensor por núcleo; vale o do
                        # processador inteiro, quase sempre o temp1.
                        for label in sorted(hwmon.glob("temp*_label")):
                            if label.read_text().startswith("Package id"):
                                temp_file = label.with_name(label.name.replace("_label", "_input"))
                                break
                    return float(temp_file.read_text()) / 1000.0
                except (OSError, ValueError):
                    continue
        return None

    def sensors(self):
        try:
            return sorted(self.hwmon_dir.iterdir())
        except OSError:
            return []

    def get_power(self, total_pct):
        """Consumo em watts lido do sensor. Sem sensor, estima só no Ryzen 7
        5800X, para o qual a conta foi feita; nas outras CPUs devolve None."""
        for hwmon in self.sensors():
            try:
                return float((hwmon / "power1_input").read_text()) / 1000000.0
            except (OSError, ValueError):
                continue
        if self.is_5800x:
            # Idle (~30W) até Full Load (~105W-140W no 5800X)
            return 30.0 + (total_pct * 0.75)
        return None

    def detect_5800x(self):
        try:
            return re.search(r"^model name.*\b5800X\b", self.cpuinfo.read_text(), re.M) is not None
        except OSError:
            return False

    def format_tooltip(self, total_pct, per_core_pct, temp, power):

        tooltip = f"🔥 CPU Monitor - b0de's computer\n"

        tooltip += f"{'='*36}\n"

        # Watts de volta no Tooltip aqui:

        tooltip += f"📊 Total: {total_pct:.1f}%"

        if temp is not None: tooltip += f" | 🌡️ {temp:.1f}°C"

        if power is not None: tooltip += f" | ⚡ {power:.1f}W"

        tooltip += "\n\n"

        core_temp = "" if temp is None else f"  {temp:>2.0f}°c"

        

        half = (len(per_core_pct) + 1) // 2

        for i in range(half):

            l_idx = i

            line = f"C{l_idx:02d}: {per_core_pct[l_idx]:>4.1f}%{core_temp}"

            r_idx = i + half

            if r_idx < len(per_core_pct):

                line += f"  |  C{r_idx:02d}: {per_core_pct[r_idx]:>4.1f}%{core_temp}"

            tooltip += line + "\n"

        return tooltip.strip()



    def get_output(self):

        total_pct, per_core_pct = self.get_cpu_data()

        temp = self.get_temperature()

        power = self.get_power(total_pct)

        

        # Sem sensor de temperatura, a cor segue só a carga.

        heat = 0.0 if temp is None else temp

        if heat > 80 or total_pct > 90: status = "critical"

        elif heat > 70 or total_pct > 70: status = "warning"

        elif heat > 55 or total_pct > 40: status = "medium"

        else: status = "good"



        # Watts de volta na Waybar aqui:

        text = f"  {total_pct:.0f}%"

        if temp is not None: text += f" {temp:.0f}°C"

        if power is not None: text += f" {power:.1f}W"

        return {

            "text": text,

            "tooltip": self.format_tooltip(total_pct, per_core_pct, temp, power),

            "class": status

        }



def main():

    monitor = CPUMonitor()

    # --once: print a single reading and exit (for polling bars like the
    # Omarchy shell). The first sample has no delta, so take two.
    if "--once" in sys.argv:
        monitor.get_output()
        time.sleep(1)
        print(json.dumps(monitor.get_output()), flush=True)
        return

    while True:

        print(json.dumps(monitor.get_output()), flush=True)

        time.sleep(2)



if __name__ == "__main__":

    main()
