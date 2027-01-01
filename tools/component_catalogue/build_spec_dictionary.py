#!/usr/bin/env python3
"""
Builds EloRack's offline electronics Technical Specification Dictionary.

Combines:
1. Canonical parameter definitions aligned with standard IEEE/IEC electronics
   terminology and the EloRack KiCad 8.0.8 catalogue schema.
2. Observed specification keys mined directly from assets/catalogue/component_catalogue.json
   for provenance grounding (no fabricated component-specific ratings).

Outputs:
- assets/catalogue/spec_dictionary.json
- tools/component_catalogue/reports/spec_dictionary_report.json
"""

from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CAT_PATH = ROOT / "assets" / "catalogue" / "component_catalogue.json"
OUT_DICT = ROOT / "assets" / "catalogue" / "spec_dictionary.json"
OUT_REPORT = Path(__file__).resolve().parent / "reports" / "spec_dictionary_report.json"

# Canonical specification entries:
# type: text | integer | decimal | numberUnit | rangeUnit | singleSelect | multiSelect | boolean
SPECS = [
    # --- Electrical ---
    {"id": "operating_voltage", "label": "Operating Voltage", "group": "Electrical", "type": "rangeUnit", "units": ["V", "mV"], "aliases": ["Voltage", "Op Voltage", "Nominal Voltage", "Vcc", "VDD"], "categories": ["microcontrollers", "sensors", "actuators", "communication", "displays", "power", "misc"]},
    {"id": "input_voltage", "label": "Input Voltage", "group": "Electrical", "type": "rangeUnit", "units": ["V", "mV"], "aliases": ["Vin", "Input Supply", "Supply Input"], "categories": ["power", "microcontrollers", "actuators"]},
    {"id": "output_voltage", "label": "Output Voltage", "group": "Electrical", "type": "rangeUnit", "units": ["V", "mV"], "aliases": ["Vout", "Regulated Output"], "categories": ["power", "sensors"]},
    {"id": "supply_voltage", "label": "Supply Voltage", "group": "Electrical", "type": "rangeUnit", "units": ["V", "mV"], "aliases": ["Vs", "Power Supply Voltage"], "categories": ["sensors", "displays", "communication", "power"]},
    {"id": "logic_voltage", "label": "Logic Voltage", "group": "Electrical", "type": "singleSelect", "values": ["1.8V", "2.5V", "3.3V", "5V", "3.3V / 5V tolerant", "12V", "24V"], "aliases": ["Logic Level", "I/O Voltage", "IO Voltage"], "categories": ["microcontrollers", "sensors", "communication", "displays"]},
    {"id": "max_voltage", "label": "Maximum Voltage", "group": "Electrical", "type": "numberUnit", "units": ["V", "mV", "kV"], "aliases": ["Voltage Rating", "Max Voltage", "Vmax", "Breakdown Voltage"], "categories": ["passives", "power", "actuators"]},
    {"id": "current", "label": "Current", "group": "Electrical", "type": "numberUnit", "units": ["A", "mA", "µA"], "aliases": ["Current Rating", "Nominal Current"], "categories": ["power", "actuators", "misc"]},
    {"id": "supply_current", "label": "Supply Current", "group": "Electrical", "type": "numberUnit", "units": ["mA", "µA", "A"], "aliases": ["Is", "Quiescent Current", "Iq"], "categories": ["sensors", "microcontrollers", "communication"]},
    {"id": "operating_current", "label": "Operating Current", "group": "Electrical", "type": "numberUnit", "units": ["mA", "µA", "A"], "aliases": ["Active Current", "Icc", "Idd"], "categories": ["microcontrollers", "sensors", "displays", "communication"]},
    {"id": "output_current", "label": "Output Current", "group": "Electrical", "type": "numberUnit", "units": ["A", "mA"], "aliases": ["Iout", "Max Output Current"], "categories": ["power", "actuators"]},
    {"id": "max_current", "label": "Maximum Current", "group": "Electrical", "type": "numberUnit", "units": ["A", "mA"], "aliases": ["Peak Current", "Imax"], "categories": ["power", "actuators", "passives"]},
    {"id": "power_consumption", "label": "Power Consumption", "group": "Electrical", "type": "numberUnit", "units": ["mW", "W", "µW"], "aliases": ["Power Draw", "Typ Power"], "categories": ["microcontrollers", "sensors", "displays", "communication"]},
    {"id": "power_rating", "label": "Power Rating", "group": "Electrical", "type": "numberUnit", "units": ["W", "mW"], "aliases": ["Max Power", "Wattage", "Dissipation"], "categories": ["passives", "power"]},
    {"id": "resistance", "label": "Resistance", "group": "Electrical", "type": "numberUnit", "units": ["Ω", "kΩ", "MΩ", "mΩ"], "aliases": ["Value (Ohm)", "Ohms", "R"], "categories": ["passives"]},
    {"id": "capacitance", "label": "Capacitance", "group": "Electrical", "type": "numberUnit", "units": ["pF", "nF", "µF", "mF", "F"], "aliases": ["Cap Value", "C"], "categories": ["passives"]},
    {"id": "inductance", "label": "Inductance", "group": "Electrical", "type": "numberUnit", "units": ["nH", "µH", "mH", "H"], "aliases": ["Inductor Value", "L"], "categories": ["passives"]},
    {"id": "impedance", "label": "Impedance", "group": "Electrical", "type": "numberUnit", "units": ["Ω", "kΩ"], "aliases": ["Input Impedance", "Output Impedance", "Z"], "categories": ["communication", "passives", "misc"]},
    {"id": "tolerance", "label": "Tolerance", "group": "Electrical", "type": "singleSelect", "values": ["±0.1%", "±0.5%", "±1%", "±2%", "±5%", "±10%", "±20%"], "aliases": ["Tol", "Precision"], "categories": ["passives", "sensors"]},
    {"id": "esr", "label": "ESR", "group": "Electrical", "type": "numberUnit", "units": ["mΩ", "Ω"], "aliases": ["Equivalent Series Resistance"], "categories": ["passives"]},
    {"id": "ripple_voltage", "label": "Output Ripple", "group": "Electrical", "type": "numberUnit", "units": ["mVpp", "mV"], "aliases": ["Ripple Voltage"], "categories": ["power"]},
    {"id": "switching_freq", "label": "Switching Frequency", "group": "Electrical", "type": "numberUnit", "units": ["kHz", "MHz"], "aliases": ["PWM Frequency", "Fsw"], "categories": ["power"]},
    {"id": "efficiency", "label": "Efficiency", "group": "Electrical", "type": "numberUnit", "units": ["%"], "aliases": ["Conversion Efficiency"], "categories": ["power"]},
    {"id": "isolation_voltage", "label": "Isolation Voltage", "group": "Electrical", "type": "numberUnit", "units": ["Vrms", "kV"], "aliases": ["Galvanic Isolation"], "categories": ["power", "actuators", "communication"]},
    {"id": "forward_voltage", "label": "Forward Voltage", "group": "Electrical", "type": "numberUnit", "units": ["V", "mV"], "aliases": ["Vf", "LED Drop"], "categories": ["passives", "displays", "misc"]},
    {"id": "rds_on", "label": "RDS(on)", "group": "Electrical", "type": "numberUnit", "units": ["mΩ", "Ω"], "aliases": ["On Resistance"], "categories": ["actuators", "power", "passives"]},
    {"id": "sleep_current", "label": "Sleep Current", "group": "Electrical", "type": "numberUnit", "units": ["µA", "nA", "mA"], "aliases": ["Deep Sleep Current", "Standby Current"], "categories": ["microcontrollers", "communication", "sensors"]},

    # --- Processing & Memory ---
    {"id": "microcontroller", "label": "Microcontroller", "group": "Processing & Memory", "type": "text", "aliases": ["MCU", "Chip", "SoC"], "categories": ["microcontrollers", "communication", "displays"]},
    {"id": "processor", "label": "Processor", "group": "Processing & Memory", "type": "text", "aliases": ["CPU", "Core"], "categories": ["microcontrollers"]},
    {"id": "architecture", "label": "Architecture", "group": "Processing & Memory", "type": "singleSelect", "values": ["ARM Cortex-M0+", "ARM Cortex-M3", "ARM Cortex-M4", "ARM Cortex-M7", "ARM Cortex-M33", "Xtensa LX6", "Xtensa LX7", "RISC-V RV32", "AVR 8-bit", "8051", "PIC", "Other"], "aliases": ["ISA", "Core Arch"], "categories": ["microcontrollers"]},
    {"id": "core_count", "label": "Core Count", "group": "Processing & Memory", "type": "integer", "aliases": ["Cores", "CPU Cores"], "categories": ["microcontrollers"]},
    {"id": "clock_speed", "label": "Clock Speed", "group": "Processing & Memory", "type": "numberUnit", "units": ["MHz", "GHz", "kHz", "Hz"], "aliases": ["Clock", "Frequency (CPU)", "Max Clock", "Fcpu"], "categories": ["microcontrollers"]},
    {"id": "sram", "label": "SRAM", "group": "Processing & Memory", "type": "numberUnit", "units": ["KB", "B", "MB"], "aliases": ["Static RAM"], "categories": ["microcontrollers"]},
    {"id": "flash_memory", "label": "Flash Memory", "group": "Processing & Memory", "type": "numberUnit", "units": ["MB", "KB"], "aliases": ["Flash", "Program Memory"], "categories": ["microcontrollers"]},
    {"id": "eeprom", "label": "EEPROM", "group": "Processing & Memory", "type": "numberUnit", "units": ["KB", "B"], "aliases": ["Non-Volatile Memory"], "categories": ["microcontrollers"]},
    {"id": "ram", "label": "RAM", "group": "Processing & Memory", "type": "numberUnit", "units": ["MB", "KB", "GB"], "aliases": ["Memory", "PSRAM"], "categories": ["microcontrollers"]},
    {"id": "storage_capacity", "label": "Storage Capacity", "group": "Processing & Memory", "type": "numberUnit", "units": ["GB", "MB", "KB"], "aliases": ["Storage", "Capacity"], "categories": ["misc", "microcontrollers"]},
    {"id": "adc_resolution", "label": "ADC Resolution", "group": "Processing & Memory", "type": "numberUnit", "units": ["bit"], "aliases": ["ADC Bits"], "categories": ["microcontrollers", "sensors"]},
    {"id": "dac_resolution", "label": "DAC Resolution", "group": "Processing & Memory", "type": "numberUnit", "units": ["bit"], "aliases": ["DAC Bits"], "categories": ["microcontrollers"]},
    {"id": "resolution", "label": "Resolution", "group": "Processing & Memory", "type": "text", "aliases": ["Measurement Resolution", "Sensitivity Bits"], "categories": ["sensors", "displays"]},
    {"id": "fpu", "label": "Hardware FPU", "group": "Processing & Memory", "type": "boolean", "aliases": ["Floating Point Unit"], "categories": ["microcontrollers"]},

    # --- Pins & Interfaces ---
    {"id": "pin_count", "label": "Pin Count", "group": "Pins & Interfaces", "type": "integer", "aliases": ["Pins", "Total Pins", "Leads"], "categories": ["microcontrollers", "sensors", "communication", "displays", "misc"]},
    {"id": "gpio_pins", "label": "GPIO Pins", "group": "Pins & Interfaces", "type": "integer", "aliases": ["GPIO", "General Purpose I/O", "GPIOs"], "categories": ["microcontrollers"]},
    {"id": "digital_io", "label": "Digital I/O", "group": "Pins & Interfaces", "type": "integer", "aliases": ["Digital Pins"], "categories": ["microcontrollers"]},
    {"id": "analog_input", "label": "Analog Input", "group": "Pins & Interfaces", "type": "integer", "aliases": ["Analog Pins", "Analog In"], "categories": ["microcontrollers", "sensors"]},
    {"id": "analog_output", "label": "Analog Output", "group": "Pins & Interfaces", "type": "integer", "aliases": ["Analog Out"], "categories": ["microcontrollers", "sensors"]},
    {"id": "pwm_pins", "label": "PWM Pins", "group": "Pins & Interfaces", "type": "integer", "aliases": ["PWM Channels"], "categories": ["microcontrollers", "actuators"]},
    {"id": "adc_channels", "label": "ADC Channels", "group": "Pins & Interfaces", "type": "integer", "aliases": ["ADC Inputs"], "categories": ["microcontrollers"]},
    {"id": "dac_channels", "label": "DAC Channels", "group": "Pins & Interfaces", "type": "integer", "aliases": ["DAC Outputs"], "categories": ["microcontrollers"]},
    {"id": "connector_type", "label": "Connector Type", "group": "Pins & Interfaces", "type": "singleSelect", "values": ["Pin Header (2.54mm)", "USB-C", "Micro-USB", "Mini-USB", "JST-PH", "JST-XH", "RJ45", "Screw Terminal", "SMA", "U.FL / IPEX", "FFC / FPC", "Barrel Jack", "Qwiic / STEMMA QT", "Other"], "aliases": ["Connector", "Port Type"], "categories": ["misc", "communication", "power", "microcontrollers", "sensors"]},
    {"id": "host_interface", "label": "Host Interface", "group": "Pins & Interfaces", "type": "multiSelect", "values": ["I2C", "SPI", "UART", "USART", "USB", "CAN", "RS-232", "RS-485", "GPIO", "PWM", "OneWire", "SDIO", "I2S", "Analog", "Parallel 8-bit", "Other"], "aliases": ["Interface", "Bus", "Hardware Interface"], "categories": ["microcontrollers", "sensors", "communication", "displays", "actuators"]},
    {"id": "communication_interface", "label": "Communication Interface", "group": "Pins & Interfaces", "type": "multiSelect", "values": ["I2C", "SPI", "UART", "USB", "Ethernet", "CAN", "RS-485", "Modbus RTU", "OneWire", "SDIO", "I2S", "Other"], "aliases": ["Comm Interface", "Serial Interface"], "categories": ["communication", "sensors", "microcontrollers"]},
    {"id": "signal_input", "label": "Signal Input", "group": "Pins & Interfaces", "type": "text", "aliases": ["Input Signal", "Trigger Signal"], "categories": ["actuators", "sensors"]},
    {"id": "signal_output", "label": "Signal Output", "group": "Pins & Interfaces", "type": "text", "aliases": ["Output Signal", "Echo Signal"], "categories": ["sensors", "actuators"]},
    {"id": "i2c_address", "label": "Default I2C Address", "group": "Pins & Interfaces", "type": "text", "aliases": ["I2C Addr"], "categories": ["sensors", "displays"]},

    # --- Networking & Wireless ---
    {"id": "wireless", "label": "Wireless", "group": "Networking & Wireless", "type": "multiSelect", "values": ["Wi-Fi", "Bluetooth Classic", "BLE", "LoRa", "Zigbee", "Thread", "Matter", "NFC", "RFID", "UWB", "Sub-GHz RF", "2.4GHz RF", "GNSS / GPS", "Cellular (LTE/NB-IoT)", "None", "Other"], "aliases": ["Radio", "RF", "Wireless Connectivity"], "categories": ["microcontrollers", "communication"]},
    {"id": "network_stack", "label": "Network Stack", "group": "Networking & Wireless", "type": "multiSelect", "values": ["IPv4", "IPv6", "TCP", "UDP", "ICMP", "ARP", "DHCP", "DNS", "PPPoE", "Ethernet MAC/PHY", "Other"], "aliases": ["TCP/IP Stack", "Embedded Stack"], "categories": ["communication", "microcontrollers"]},
    {"id": "network_interface", "label": "Network Interface", "group": "Networking & Wireless", "type": "multiSelect", "values": ["10/100 Ethernet (RJ45)", "Gigabit Ethernet", "Wi-Fi 802.11", "BLE", "LoRaWAN", "CAN Bus", "RS-485", "Other"], "aliases": ["LAN Interface", "PHY Interface"], "categories": ["communication"]},
    {"id": "supported_protocols", "label": "Supported Protocols", "group": "Networking & Wireless", "type": "multiSelect", "values": ["MQTT", "HTTP", "HTTPS", "WebSocket", "CoAP", "Modbus TCP", "Modbus RTU", "TLS / SSL", "SNTP", "FTP", "mDNS", "Other"], "aliases": ["Protocols", "Application Protocols"], "categories": ["communication", "microcontrollers"]},
    {"id": "communication_protocol", "label": "Communication Protocol", "group": "Networking & Wireless", "type": "multiSelect", "values": ["I2C", "SPI", "UART", "CAN", "LIN", "RS-485", "RS-232", "OneWire", "DMX512", "LoRaWAN", "Other"], "aliases": ["Protocol", "Fieldbus"], "categories": ["communication", "sensors", "actuators"]},
    {"id": "frequency", "label": "Frequency", "group": "Networking & Wireless", "type": "numberUnit", "units": ["MHz", "GHz", "kHz", "Hz"], "aliases": ["RF Frequency", "Band", "Operating Frequency"], "categories": ["communication", "actuators", "misc"]},
    {"id": "carrier_frequency", "label": "Carrier Frequency", "group": "Networking & Wireless", "type": "numberUnit", "units": ["MHz", "GHz", "kHz"], "aliases": ["Center Frequency"], "categories": ["communication"]},
    {"id": "data_rate", "label": "Data Rate", "group": "Networking & Wireless", "type": "numberUnit", "units": ["Mbps", "kbps", "bps", "Gbps"], "aliases": ["Baud Rate", "Throughput", "Bitrate"], "categories": ["communication", "sensors"]},
    {"id": "network_speed", "label": "Network Speed", "group": "Networking & Wireless", "type": "singleSelect", "values": ["10 Mbps", "10/100 Mbps", "1 Gbps", "2.5 Gbps", "Other"], "aliases": ["Link Speed", "Ethernet Speed"], "categories": ["communication"]},
    {"id": "communication_range", "label": "Communication Range", "group": "Networking & Wireless", "type": "numberUnit", "units": ["m", "km", "cm"], "aliases": ["Range", "RF Range", "Read Range"], "categories": ["communication", "sensors"]},
    {"id": "antenna_type", "label": "Antenna Type", "group": "Networking & Wireless", "type": "singleSelect", "values": ["PCB Trace", "Ceramic Chip", "External SMA", "U.FL / IPEX", "Spring Coil", "Wire Monopole", "Loop Coil", "None"], "aliases": ["Antenna"], "categories": ["communication", "microcontrollers"]},
    {"id": "bluetooth_version", "label": "Bluetooth Version", "group": "Networking & Wireless", "type": "singleSelect", "values": ["BT 4.0", "BT 4.2", "BT 5.0", "BT 5.1", "BT 5.2", "BT 5.3", "Other"], "aliases": ["BT Version", "BLE Version"], "categories": ["communication", "microcontrollers"]},
    {"id": "wifi_standard", "label": "Wi-Fi Standard", "group": "Networking & Wireless", "type": "singleSelect", "values": ["802.11b/g/n (Wi-Fi 4)", "802.11ac (Wi-Fi 5)", "802.11ax (Wi-Fi 6)", "802.11ah (HaLow)", "Other"], "aliases": ["Wi-Fi", "802.11"], "categories": ["communication", "microcontrollers"]},

    # --- Sensors & Environmental ---
    {"id": "temperature_range", "label": "Temperature Range", "group": "Sensors & Environmental", "type": "rangeUnit", "units": ["°C", "°F", "K"], "aliases": ["Temp Range"], "categories": ["sensors"]},
    {"id": "humidity_range", "label": "Humidity Range", "group": "Sensors & Environmental", "type": "rangeUnit", "units": ["% RH"], "aliases": ["RH Range"], "categories": ["sensors"]},
    {"id": "operating_temperature", "label": "Operating Temperature", "group": "Sensors & Environmental", "type": "rangeUnit", "units": ["°C", "°F"], "aliases": ["Operating Temp", "Ta"], "categories": ["microcontrollers", "sensors", "power", "passives", "communication", "displays", "actuators"]},
    {"id": "storage_temperature", "label": "Storage Temperature", "group": "Sensors & Environmental", "type": "rangeUnit", "units": ["°C", "°F"], "aliases": ["Storage Temp"], "categories": ["sensors", "displays", "misc"]},
    {"id": "measurement_range", "label": "Measurement Range", "group": "Sensors & Environmental", "type": "text", "aliases": ["Sensing Range", "Full Scale Range"], "categories": ["sensors"]},
    {"id": "detection_range", "label": "Detection Range", "group": "Sensors & Environmental", "type": "rangeUnit", "units": ["cm", "m", "mm"], "aliases": ["Distance Range"], "categories": ["sensors"]},
    {"id": "accuracy", "label": "Accuracy", "group": "Sensors & Environmental", "type": "text", "aliases": ["Measurement Accuracy", "Error"], "categories": ["sensors"]},
    {"id": "sensitivity", "label": "Sensitivity", "group": "Sensors & Environmental", "type": "text", "aliases": ["Gain", "Sensor Sensitivity"], "categories": ["sensors", "communication"]},
    {"id": "sampling_rate", "label": "Sampling Rate", "group": "Sensors & Environmental", "type": "numberUnit", "units": ["Hz", "kHz", "SPS"], "aliases": ["Sample Rate", "Output Data Rate", "ODR"], "categories": ["sensors", "microcontrollers"]},
    {"id": "response_time", "label": "Response Time", "group": "Sensors & Environmental", "type": "numberUnit", "units": ["ms", "s", "µs"], "aliases": ["Latency", "Settling Time"], "categories": ["sensors", "actuators"]},
    {"id": "field_of_view", "label": "Field of View", "group": "Sensors & Environmental", "type": "numberUnit", "units": ["°"], "aliases": ["FOV", "Beam Angle", "Viewing Angle"], "categories": ["sensors", "displays"]},
    {"id": "ip_rating", "label": "Ingress Protection", "group": "Sensors & Environmental", "type": "singleSelect", "values": ["IP20", "IP40", "IP54", "IP65", "IP67", "IP68", "None"], "aliases": ["IP Rating"], "categories": ["sensors", "actuators", "misc"]},

    # --- Mechanical & Packaging ---
    {"id": "package", "label": "Package", "group": "Mechanical & Packaging", "type": "text", "aliases": ["IC Package", "Form Factor", "Case"], "categories": ["passives", "microcontrollers", "sensors", "power", "communication"]},
    {"id": "footprint", "label": "Footprint", "group": "Mechanical & Packaging", "type": "text", "aliases": ["PCB Footprint", "KiCad Footprint"], "categories": ["passives", "microcontrollers", "sensors", "power", "communication", "misc"]},
    {"id": "dimensions", "label": "Dimensions", "group": "Mechanical & Packaging", "type": "text", "aliases": ["Size", "L×W×H", "Outline"], "categories": ["microcontrollers", "sensors", "actuators", "displays", "power", "misc"]},
    {"id": "length", "label": "Length", "group": "Mechanical & Packaging", "type": "numberUnit", "units": ["mm", "cm", "in"], "aliases": ["L"], "categories": ["misc", "actuators", "displays"]},
    {"id": "width", "label": "Width", "group": "Mechanical & Packaging", "type": "numberUnit", "units": ["mm", "cm", "in"], "aliases": ["W"], "categories": ["misc", "actuators", "displays"]},
    {"id": "height", "label": "Height", "group": "Mechanical & Packaging", "type": "numberUnit", "units": ["mm", "cm", "in"], "aliases": ["H", "Thickness"], "categories": ["misc", "actuators", "displays"]},
    {"id": "weight", "label": "Weight", "group": "Mechanical & Packaging", "type": "numberUnit", "units": ["g", "kg", "mg"], "aliases": ["Mass"], "categories": ["actuators", "microcontrollers", "power", "misc"]},
    {"id": "mounting_type", "label": "Mounting Type", "group": "Mechanical & Packaging", "type": "singleSelect", "values": ["Through-hole", "Surface Mount (SMD)", "Panel Mount", "DIN Rail", "Chassis Mount", "Breadboard / Header", "Screw Mount", "Other"], "aliases": ["Mount", "Mounting"], "categories": ["passives", "misc", "power", "communication", "actuators"]},
    {"id": "pin_pitch", "label": "Pin Pitch", "group": "Mechanical & Packaging", "type": "numberUnit", "units": ["mm", "mil", "in"], "aliases": ["Lead Pitch", "Pitch"], "categories": ["passives", "misc", "microcontrollers", "displays"]},
    {"id": "material", "label": "Material", "group": "Mechanical & Packaging", "type": "text", "aliases": ["Body Material", "Dielectric"], "categories": ["passives", "actuators", "misc"]},
    {"id": "connector_orientation", "label": "Connector Orientation", "group": "Mechanical & Packaging", "type": "singleSelect", "values": ["Vertical", "Right Angle (Horizontal)", "Edge Launch", "Top Entry", "Bottom Entry"], "aliases": ["Orientation"], "categories": ["misc", "communication"]},

    # --- Motors & Actuators ---
    {"id": "torque", "label": "Torque", "group": "Motors & Actuators", "type": "numberUnit", "units": ["kg·cm", "N·m", "N·cm", "oz·in"], "aliases": ["Stall Torque", "Holding Torque"], "categories": ["actuators"]},
    {"id": "rotation_range", "label": "Rotation Range", "group": "Motors & Actuators", "type": "numberUnit", "units": ["°", "turns"], "aliases": ["Travel Angle", "Sweep"], "categories": ["actuators"]},
    {"id": "rotation_speed", "label": "Rotation Speed", "group": "Motors & Actuators", "type": "numberUnit", "units": ["RPM", "s/60°"], "aliases": ["No-Load Speed", "Motor Speed"], "categories": ["actuators"]},
    {"id": "stall_current", "label": "Stall Current", "group": "Motors & Actuators", "type": "numberUnit", "units": ["A", "mA"], "aliases": ["Locked Rotor Current"], "categories": ["actuators"]},
    {"id": "step_angle", "label": "Step Angle", "group": "Motors & Actuators", "type": "numberUnit", "units": ["°"], "aliases": ["Steps per Rev"], "categories": ["actuators"]},
    {"id": "gear_ratio", "label": "Gear Ratio", "group": "Motors & Actuators", "type": "text", "aliases": ["Reduction Ratio"], "categories": ["actuators"]},
    {"id": "control_signal", "label": "Control Signal", "group": "Motors & Actuators", "type": "singleSelect", "values": ["PWM (50 Hz Servo)", "Step / Direction", "H-Bridge", "Relay Trigger (Active LOW)", "Relay Trigger (Active HIGH)", "Analog 0-5V", "I2C / SPI", "Other"], "aliases": ["Drive Signal"], "categories": ["actuators"]},
    {"id": "relay_contact_rating", "label": "Contact Rating", "group": "Motors & Actuators", "type": "text", "aliases": ["Load Rating", "Switching Capacity"], "categories": ["actuators"]},
    {"id": "channels", "label": "Channels", "group": "Motors & Actuators", "type": "integer", "aliases": ["Channel Count", "Relay Channels"], "categories": ["actuators", "power"]},

    # --- Displays ---
    {"id": "screen_size", "label": "Screen Size", "group": "Displays", "type": "numberUnit", "units": ["in", "mm"], "aliases": ["Diagonal Size", "Display Size"], "categories": ["displays"]},
    {"id": "display_resolution", "label": "Display Resolution", "group": "Displays", "type": "text", "aliases": ["Pixels", "Matrix Size"], "categories": ["displays"]},
    {"id": "display_technology", "label": "Display Technology", "group": "Displays", "type": "singleSelect", "values": ["OLED", "IPS LCD", "TFT LCD", "STN LCD", "E-Paper / E-Ink", "7-Segment LED", "LED Matrix", "VFD", "Other"], "aliases": ["Panel Type"], "categories": ["displays"]},
    {"id": "colour_depth", "label": "Colour Depth", "group": "Displays", "type": "singleSelect", "values": ["Monochrome (1-bit)", "Grayscale (4-bit)", "Tri-color (E-Paper)", "RGB565 (16-bit)", "RGB666 (18-bit)", "RGB888 (24-bit)", "Other"], "aliases": ["Color Depth", "Colors"], "categories": ["displays"]},
    {"id": "refresh_rate", "label": "Refresh Rate", "group": "Displays", "type": "numberUnit", "units": ["Hz"], "aliases": ["Frame Rate"], "categories": ["displays"]},
    {"id": "brightness", "label": "Brightness", "group": "Displays", "type": "numberUnit", "units": ["cd/m²", "nits", "mcd"], "aliases": ["Luminance"], "categories": ["displays"]},
    {"id": "display_interface", "label": "Display Interface", "group": "Displays", "type": "multiSelect", "values": ["I2C", "SPI", "Parallel 8-bit", "Parallel 16-bit", "RGB", "MIPI DSI", "HDMI", "LVDS", "Other"], "aliases": ["Panel Interface"], "categories": ["displays"]},
    {"id": "controller", "label": "Controller IC", "group": "Displays", "type": "text", "aliases": ["Driver IC", "Display Controller", "Controller"], "categories": ["displays", "actuators"]},
    {"id": "touch_support", "label": "Touch Support", "group": "Displays", "type": "singleSelect", "values": ["None", "Capacitive", "Resistive"], "aliases": ["Touchscreen"], "categories": ["displays"]},
]


def main() -> None:
    observed_keys: set[str] = set()
    if CAT_PATH.exists():
        cat = json.loads(CAT_PATH.read_text(encoding="utf-8"))
        for entry in cat.get("entries", []):
            for k in (entry.get("specifications") or {}).keys():
                observed_keys.add(k.strip())

    # Collect stats
    all_aliases = sum(len(s.get("aliases", [])) for s in SPECS)
    all_enum_vals = sum(len(s.get("values", [])) for s in SPECS)
    all_units = sorted({u for s in SPECS for u in s.get("units", [])})

    payload = {
        "schemaVersion": 1,
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "sources": [
            {
                "id": "elorack_iec_ieee_taxonomy",
                "name": "EloRack Electronics Specification Taxonomy",
                "description": "Canonical engineering parameter names, aliases, units, and categorical options grounded in standard IEC/IEEE electronics terminology and EloRack KiCad 8.0.8 catalogue metadata.",
                "license": "CC0-1.0 / EloRack Project",
            },
            {
                "id": "kicad_8_0_8_observed_keys",
                "name": "KiCad 8.0.8 Catalogue Observed Keys",
                "description": f"Verified specification keys observed in component_catalogue.json ({sorted(observed_keys)}).",
                "license": "CC-BY-SA-4.0 WITH KiCad-libraries-exception",
            },
        ],
        "units": all_units,
        "specifications": SPECS,
    }

    OUT_DICT.parent.mkdir(parents=True, exist_ok=True)
    OUT_DICT.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")

    report = {
        "canonicalSpecKeys": len(SPECS),
        "totalAliases": all_aliases,
        "totalEnumeratedValues": all_enum_vals,
        "supportedUnitsCount": len(all_units),
        "supportedUnits": all_units,
        "observedCatalogueKeys": sorted(observed_keys),
        "sourcesCount": len(payload["sources"]),
        "outputBytes": OUT_DICT.stat().st_size,
    }
    OUT_REPORT.parent.mkdir(parents=True, exist_ok=True)
    OUT_REPORT.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
