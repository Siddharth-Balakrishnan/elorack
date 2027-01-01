import '../models/hardware_component.dart';
import '../models/hardware_project.dart';
import '../models/stock_transaction.dart';
import '../models/workbench_layout.dart';

/// Initial demo fixtures for first-launch EloRack workspace.
///
/// Strict inventory invariant: for every component,
///   component.inUseQuantity == sum(project.allocations for component.id)
///
/// Component allocation audit:
/// - ESP32-WROOM-32D: total 12 | garden(1) + drone(1) + retro(1) = 3 in use | 9 avail
/// - Arduino Nano R3: total 8  | retro(1) = 1 in use | 7 avail
/// - DHT22 / AM2302:  total 15 | garden(2) = 2 in use | 13 avail
/// - HC-SR04:         total 10 | drone(1) = 1 in use | 9 avail
/// - SG90 Servo:      total 14 | garden(1) + drone(1) = 2 in use | 12 avail
/// - 4-Ch Relay:      total 6  | garden(1) = 1 in use | 5 avail
/// - W5500 Ethernet:  total 4  | gateway(1) = 1 in use | 3 avail (low stock: 3 <= min 4)
/// - PN532 NFC:       total 3  | 0 in use | 3 avail
class SeedData {
  SeedData._();

  static const String esp32Id = 'comp-esp32-wroom-32d';
  static const String nanoId = 'comp-arduino-nano-r3';
  static const String dht22Id = 'comp-dht22-am2302';
  static const String hcsr04Id = 'comp-hc-sr04';
  static const String sg90Id = 'comp-sg90-servo';
  static const String relay4Id = 'comp-4ch-relay';
  static const String w5500Id = 'comp-w5500-ethernet';
  static const String pn532Id = 'comp-pn532-nfc';

  static const String gardenProjectId = 'proj-smart-garden-iot';
  static const String droneProjectId = 'proj-drone-prototype';
  static const String retroProjectId = 'proj-retro-handheld';
  static const String gatewayProjectId = 'proj-network-gateway';

  static List<HardwareComponent> get components {
    final now = DateTime.now();
    return [
      HardwareComponent(
        id: esp32Id,
        name: 'ESP32-WROOM-32D',
        sku: 'MCU-ESP32-32D',
        subtitle: 'Dual-core 240MHz, 2.4GHz Wi-Fi & Bluetooth MCU',
        category: ComponentCategory.microcontrollers,
        totalQuantity: 12,
        inUseQuantity: 3,
        lowStockThreshold: 5,
        physicalLocation: 'Bin A1 • Shelf 1',
        rackId: 'rack-a',
        assetId: 'esp32_wroom_32d',
        notes: 'Primary MCU for IoT and networking projects. Keep one spare for testing.',
        isProcurementTracked: true,
        vendor: 'Robu.in',
        unitPrice: 380.0,
        specs: {
          'Operating Voltage': '3.0V - 3.6V',
          'Clock Speed': 'Dual Core 240 MHz',
          'SRAM': '520 KB',
          'Flash Memory': '4 MB SPI Flash',
          'Wireless': 'Wi-Fi 802.11 b/g/n + BT 4.2 BLE',
          'GPIO Pins': '34 Pins',
        },
        datasheetUrl:
            'https://www.espressif.com/sites/default/files/documentation/esp32-wroom-32d_esp32-wroom-32u_datasheet_en.pdf',
        pinoutUrl: 'https://randomnerdtutorials.com/esp32-pinout-reference-gpios/',
        tags: ['iot', 'wireless', 'microcontroller', 'mcu', 'bluetooth', 'wifi'],
        createdAt: now.subtract(const Duration(days: 45)),
        updatedAt: now.subtract(const Duration(hours: 3)),
      ),
      HardwareComponent(
        id: nanoId,
        name: 'Arduino Nano R3',
        sku: 'MCU-NANO-R3',
        subtitle: 'Compact ATmega328P 5V Development Board',
        category: ComponentCategory.microcontrollers,
        totalQuantity: 8,
        inUseQuantity: 1,
        lowStockThreshold: 3,
        physicalLocation: 'Bin A2 • Shelf 1',
        rackId: 'rack-a',
        assetId: 'arduino_nano_r3',
        isProcurementTracked: true,
        vendor: 'Robu.in',
        unitPrice: 280.0,
        specs: {
          'Microcontroller': 'ATmega328P',
          'Operating Voltage': '5V DC',
          'Clock Speed': '16 MHz',
          'Digital I/O': '14 Pins (6 PWM)',
          'Analog Inputs': '8 Pins',
          'EEPROM': '1 KB',
        },
        datasheetUrl:
            'https://docs.arduino.cc/resources/datasheets/A000005-datasheet.pdf',
        pinoutUrl: 'https://docs.arduino.cc/hardware/nano/',
        tags: ['arduino', 'mcu', '5v', 'starter', 'atmega328p'],
        createdAt: now.subtract(const Duration(days: 40)),
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
      HardwareComponent(
        id: dht22Id,
        name: 'DHT22 / AM2302',
        sku: 'SEN-DHT22-AM',
        subtitle: 'High Precision Temperature & Humidity Digital Sensor',
        category: ComponentCategory.sensors,
        totalQuantity: 15,
        inUseQuantity: 2,
        lowStockThreshold: 5,
        physicalLocation: 'Bin B1 • Shelf 2',
        rackId: 'rack-b',
        assetId: 'dht22_sensor',
        isProcurementTracked: true,
        vendor: 'Mouser',
        unitPrice: 320.0,
        specs: {
          'Power Supply': '3.3V - 5.5V DC',
          'Temperature Range': '-40°C to 80°C (±0.5°C)',
          'Humidity Range': '0-100% RH (±2% RH)',
          'Sampling Period': '2 Seconds',
          'Signal Output': 'Single-bus digital signal',
        },
        datasheetUrl:
            'https://www.sparkfun.com/datasheets/Sensors/Temperature/DHT22.pdf',
        pinoutUrl:
            'https://components101.com/sensors/dht22-pinout-specs-datasheet',
        tags: ['sensor', 'temperature', 'humidity', 'weather', 'digital'],
        createdAt: now.subtract(const Duration(days: 35)),
        updatedAt: now.subtract(const Duration(hours: 12)),
      ),
      HardwareComponent(
        id: hcsr04Id,
        name: 'HC-SR04 Ultrasonic',
        sku: 'SEN-HC-SR04',
        subtitle: 'Non-contact Ultrasonic Distance Sensor (2cm - 400cm)',
        category: ComponentCategory.sensors,
        totalQuantity: 10,
        inUseQuantity: 1,
        lowStockThreshold: 4,
        physicalLocation: 'Bin B2 • Shelf 2',
        rackId: 'rack-b',
        assetId: 'hc_sr04',
        isProcurementTracked: true,
        vendor: 'Robu.in',
        unitPrice: 85.0,
        specs: {
          'Operating Voltage': '5V DC',
          'Working Current': '15 mA',
          'Ranging Distance': '2 cm - 400 cm',
          'Measuring Angle': '15 Degrees',
          'Trigger Signal': '10µs TTL pulse',
        },
        datasheetUrl:
            'https://www.electroschematics.com/wp-content/uploads/2013/07/HCSR04-datasheet.pdf',
        pinoutUrl:
            'https://components101.com/sensors/ultrasonic-sensor-working-pinout-datasheet',
        tags: ['sensor', 'sonar', 'distance', 'robotics', 'ranging'],
        createdAt: now.subtract(const Duration(days: 30)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      HardwareComponent(
        id: sg90Id,
        name: 'SG90 Micro Servo',
        sku: 'ACT-SG90-9G',
        subtitle: '9g 180° Mini Analog Servo Motor with Horns',
        category: ComponentCategory.actuators,
        totalQuantity: 14,
        inUseQuantity: 2,
        lowStockThreshold: 5,
        physicalLocation: 'Bin C1 • Shelf 3',
        rackId: 'rack-c',
        assetId: 'sg90_servo',
        isProcurementTracked: true,
        vendor: 'Robu.in',
        unitPrice: 110.0,
        specs: {
          'Operating Voltage': '4.8V - 6.0V DC',
          'Weight': '9 grams',
          'Stall Torque': '1.8 kg-cm (4.8V)',
          'Operating Speed': '0.12 s / 60 degrees',
          'Rotation Angle': '180 Degrees',
        },
        datasheetUrl:
            'https://components101.com/motors/servo-motor-basics-pinout-datasheet',
        tags: ['servo', 'motor', 'actuator', 'pwm', 'robotics'],
        createdAt: now.subtract(const Duration(days: 28)),
        updatedAt: now.subtract(const Duration(hours: 6)),
      ),
      HardwareComponent(
        id: relay4Id,
        name: '4-Channel Relay Board',
        sku: 'PWR-RLY-4CH',
        subtitle: 'Optocoupler Isolated 5V Relay Module for AC/DC loads',
        category: ComponentCategory.power,
        totalQuantity: 6,
        inUseQuantity: 1,
        lowStockThreshold: 3,
        physicalLocation: 'Bin C3 • Shelf 3',
        rackId: 'rack-c',
        assetId: 'relay_4ch',
        isProcurementTracked: true,
        vendor: 'Digi-Key',
        unitPrice: 220.0,
        specs: {
          'Trigger Voltage': '5V DC (Active Low)',
          'Max AC Load': '250V AC / 10A',
          'Max DC Load': '30V DC / 10A',
          'Optoisolator': 'PC817 onboard',
          'Channels': '4 Independent SPDT relays',
        },
        datasheetUrl: 'https://www.electronicshub.org/4-channel-relay-module/',
        tags: ['relay', 'power', 'switch', 'ac-control', 'automation'],
        createdAt: now.subtract(const Duration(days: 25)),
        updatedAt: now.subtract(const Duration(hours: 18)),
      ),
      HardwareComponent(
        id: w5500Id,
        name: 'W5500 Ethernet Module',
        sku: 'COM-W5500-SPI',
        subtitle: 'Hardwired TCP/IP SPI Ethernet Network Controller',
        category: ComponentCategory.communication,
        totalQuantity: 4,
        inUseQuantity: 1,
        lowStockThreshold: 4,
        physicalLocation: 'Bin D1 • Shelf 4',
        rackId: 'rack-d',
        assetId: 'w5500_ethernet',
        isProcurementTracked: true,
        vendor: 'Digi-Key',
        unitPrice: 420.0,
        specs: {
          'Network Stack': 'Hardwired TCP/IP (TCP, UDP, IPv4, ICMP, ARP)',
          'Host Interface': 'SPI (Mode 0, 3) up to 80 MHz',
          'Internal Memory': '32 KB TX/RX buffers',
          'Operating Voltage': '3.3V (5V I/O Tolerant)',
          'Speed': '10/100 Mbps Base-TX Auto-Negotiation',
        },
        datasheetUrl: 'https://docs.wiznet.io/Product/iEthernet/W5500/overview',
        tags: ['ethernet', 'networking', 'spi', 'internet', 'lan'],
        createdAt: now.subtract(const Duration(days: 20)),
        updatedAt: now.subtract(const Duration(days: 3)),
      ),
      HardwareComponent(
        id: pn532Id,
        name: 'PN532 NFC Reader',
        sku: 'COM-PN532-V3',
        subtitle: '13.56MHz Contactless RFID/NFC Module (I2C/SPI/HSU)',
        category: ComponentCategory.communication,
        totalQuantity: 3,
        inUseQuantity: 0,
        lowStockThreshold: 2,
        physicalLocation: 'Bin D2 • Shelf 4',
        rackId: 'rack-d',
        isProcurementTracked: true,
        vendor: 'Robu.in',
        unitPrice: 490.0,
        specs: {
          'Carrier Frequency': '13.56 MHz',
          'Host Interfaces': 'I2C, SPI, High-Speed UART',
          'Operating Voltage': '3.3V - 5.5V',
          'Communication Range': '5 cm - 7 cm',
          'Supported Protocols': 'ISO14443 Type A & B, MIFARE, FeliCa',
        },
        datasheetUrl: 'https://www.nxp.com/docs/en/data-sheet/PN532_C1.pdf',
        tags: ['nfc', 'rfid', 'contactless', 'communication', 'security'],
        createdAt: now.subtract(const Duration(days: 15)),
        updatedAt: now.subtract(const Duration(days: 5)),
      ),
    ];
  }

  static List<HardwareProject> get projects {
    final now = DateTime.now();
    return [
      HardwareProject(
        id: gardenProjectId,
        name: 'Smart Garden IoT',
        description: 'Environmental monitoring & auto irrigation',
        categoryIconKey: 'iot',
        heroAssetId: 'esp32_wroom_32d',
        status: ProjectStatus.inProgress,
        priority: ProjectPriority.high,
        completionPercent: 62,
        healthScore: 92,
        targetDate: now.add(const Duration(days: 14)),
        teamMembers: ['Alex Vardhan', 'Priya S.'],
        allocations: const [
          ProjectAllocation(componentId: esp32Id, quantity: 1),
          ProjectAllocation(componentId: dht22Id, quantity: 2),
          ProjectAllocation(componentId: relay4Id, quantity: 1),
          ProjectAllocation(componentId: sg90Id, quantity: 1),
        ],
        createdAt: now.subtract(const Duration(days: 20)),
        updatedAt: now.subtract(const Duration(hours: 4)),
      ),
      HardwareProject(
        id: droneProjectId,
        name: 'Drone Prototype',
        description: 'Collision avoidance & ultrasonic altitude telemetry',
        categoryIconKey: 'drone',
        heroAssetId: 'hc_sr04',
        status: ProjectStatus.planning,
        priority: ProjectPriority.medium,
        completionPercent: 27,
        healthScore: 85,
        targetDate: now.add(const Duration(days: 35)),
        teamMembers: ['Alex Vardhan', 'Rohan K.', 'David M.'],
        allocations: const [
          ProjectAllocation(componentId: esp32Id, quantity: 1),
          ProjectAllocation(componentId: hcsr04Id, quantity: 1),
          ProjectAllocation(componentId: sg90Id, quantity: 1),
        ],
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      HardwareProject(
        id: retroProjectId,
        name: 'Retro Handheld',
        description: 'Portable emulator console with auxiliary DAC audio',
        categoryIconKey: 'gaming',
        heroAssetId: 'arduino_nano_r3',
        status: ProjectStatus.completed,
        priority: ProjectPriority.low,
        completionPercent: 100,
        healthScore: 98,
        targetDate: now.subtract(const Duration(days: 5)),
        teamMembers: ['Alex Vardhan'],
        allocations: const [
          ProjectAllocation(componentId: esp32Id, quantity: 1),
          ProjectAllocation(componentId: nanoId, quantity: 1),
        ],
        createdAt: now.subtract(const Duration(days: 45)),
        updatedAt: now.subtract(const Duration(days: 5)),
      ),
      HardwareProject(
        id: gatewayProjectId,
        name: 'Network Lab Gateway',
        description: 'Local monitoring and SPI Ethernet forwarding',
        categoryIconKey: 'automation',
        heroAssetId: 'w5500_ethernet',
        status: ProjectStatus.inProgress,
        priority: ProjectPriority.medium,
        completionPercent: 48,
        healthScore: 90,
        targetDate: now.add(const Duration(days: 22)),
        teamMembers: ['Alex Vardhan'],
        allocations: const [
          ProjectAllocation(componentId: w5500Id, quantity: 1),
        ],
        createdAt: now.subtract(const Duration(days: 14)),
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }

  static List<StockTransaction> get transactions {
    final now = DateTime.now();
    return [
      StockTransaction(
        id: 'tx-001',
        componentId: esp32Id,
        projectId: gardenProjectId,
        projectName: 'Smart Garden IoT',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Main telemetry & Wi-Fi MQTT broker controller',
        timestamp: now.subtract(const Duration(days: 18)),
      ),
      StockTransaction(
        id: 'tx-002',
        componentId: dht22Id,
        projectId: gardenProjectId,
        projectName: 'Smart Garden IoT',
        type: TransactionType.checkout,
        quantityDelta: -2,
        note: 'Canopy and soil surface humidity sensors',
        timestamp: now.subtract(const Duration(days: 18)),
      ),
      StockTransaction(
        id: 'tx-003',
        componentId: relay4Id,
        projectId: gardenProjectId,
        projectName: 'Smart Garden IoT',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Water mist pump & grow lamp switching',
        timestamp: now.subtract(const Duration(days: 15)),
      ),
      StockTransaction(
        id: 'tx-004',
        componentId: esp32Id,
        projectId: droneProjectId,
        projectName: 'Drone Prototype',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Flight telemetry & ESP-NOW ground link',
        timestamp: now.subtract(const Duration(days: 8)),
      ),
      StockTransaction(
        id: 'tx-005',
        componentId: hcsr04Id,
        projectId: droneProjectId,
        projectName: 'Drone Prototype',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Downward ground-proximity altitude sensor',
        timestamp: now.subtract(const Duration(days: 7)),
      ),
      StockTransaction(
        id: 'tx-006',
        componentId: esp32Id,
        projectId: retroProjectId,
        projectName: 'Retro Handheld',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Core emulator engine & frame renderer',
        timestamp: now.subtract(const Duration(days: 30)),
      ),
      StockTransaction(
        id: 'tx-007',
        componentId: nanoId,
        projectId: retroProjectId,
        projectName: 'Retro Handheld',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Dedicated audio wave generator & DAC bridge',
        timestamp: now.subtract(const Duration(days: 30)),
      ),
      StockTransaction(
        id: 'tx-008',
        componentId: sg90Id,
        type: TransactionType.restock,
        quantityDelta: 10,
        note: 'Bulk restock from Robu.in delivery',
        timestamp: now.subtract(const Duration(days: 12)),
      ),
      StockTransaction(
        id: 'tx-009',
        componentId: dht22Id,
        type: TransactionType.audit,
        quantityDelta: 2,
        note: 'Annual laboratory physical inventory count adjustment',
        timestamp: now.subtract(const Duration(days: 5)),
      ),
      StockTransaction(
        id: 'tx-010',
        componentId: w5500Id,
        projectId: gatewayProjectId,
        projectName: 'Network Lab Gateway',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Primary wired SPI Ethernet uplink',
        timestamp: now.subtract(const Duration(days: 4)),
      ),
      StockTransaction(
        id: 'tx-011',
        componentId: sg90Id,
        projectId: gardenProjectId,
        projectName: 'Smart Garden IoT',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Ventilation louver damper servo',
        timestamp: now.subtract(const Duration(days: 11)),
      ),
      StockTransaction(
        id: 'tx-012',
        componentId: sg90Id,
        projectId: droneProjectId,
        projectName: 'Drone Prototype',
        type: TransactionType.checkout,
        quantityDelta: -1,
        note: 'Camera tilt gimbal test',
        timestamp: now.subtract(const Duration(days: 6)),
      ),
    ];
  }

  /// Default initial spatial rack arrangement matching the approved Vault reference.
  static List<RackLayout> get defaultRacks => const [
        RackLayout(
          rackId: 'rack-a',
          code: 'Rack A',
          name: 'Microcontrollers',
          x: 20,
          y: 44,
          variant: 0,
        ),
        RackLayout(
          rackId: 'rack-b',
          code: 'Rack B',
          name: 'Sensors',
          x: 332,
          y: 120,
          variant: 2,
        ),
        RackLayout(
          rackId: 'rack-c',
          code: 'Rack C',
          name: 'Actuators & Power',
          x: 332,
          y: 526,
          variant: 4,
        ),
        RackLayout(
          rackId: 'rack-d',
          code: 'Rack D',
          name: 'Networking',
          x: 20,
          y: 512,
          variant: 5,
        ),
      ];

  /// Default world positions for demo project nodes on the Vault workbench canvas.
  static List<ProjectNodeLayout> get defaultProjectNodes => const [
        ProjectNodeLayout(projectId: gardenProjectId, x: 56, y: 424),
        ProjectNodeLayout(projectId: droneProjectId, x: 676, y: 264),
        ProjectNodeLayout(projectId: retroProjectId, x: 676, y: 112),
        ProjectNodeLayout(projectId: gatewayProjectId, x: 368, y: 928),
      ];

  /// Clearly demo-scoped workbench annotations mirroring the approved Vault reference.
  static List<WorkbenchAnnotation> get defaultAnnotations => const [
        WorkbenchAnnotation(
          id: 'note-esp32-voltage',
          type: AnnotationType.warningSticker,
          text: '3.3V only!',
          x: 184,
          y: 66,
          rotation: -0.10,
          attachedType: AnnotationAttachmentType.component,
          attachedId: esp32Id,
        ),
        WorkbenchAnnotation(
          id: 'note-hcsr04-tested',
          type: AnnotationType.testedBadge,
          text: "Tested Nov '26",
          x: 454,
          y: 472,
          rotation: 0.0,
          attachedType: AnnotationAttachmentType.component,
          attachedId: hcsr04Id,
        ),
        WorkbenchAnnotation(
          id: 'note-w5500-order',
          type: AnnotationType.stickyNote,
          text: 'Ordered\n5 more!',
          x: 214,
          y: 816,
          rotation: -0.06,
          attachedType: AnnotationAttachmentType.component,
          attachedId: w5500Id,
        ),
      ];

  static List<ScanHistoryEntry> get defaultScanHistory {
    final now = DateTime.now();
    return [
      ScanHistoryEntry(
        code: 'MCU-ESP32-32D',
        componentId: esp32Id,
        isManual: false,
        timestamp: now.subtract(const Duration(minutes: 18)),
      ),
      ScanHistoryEntry(
        code: 'MCU-NANO-R3',
        componentId: nanoId,
        isManual: false,
        timestamp: now.subtract(const Duration(hours: 2)),
      ),
      ScanHistoryEntry(
        code: 'SEN-DHT22-AM',
        componentId: dht22Id,
        isManual: true,
        timestamp: now.subtract(const Duration(hours: 5)),
      ),
    ];
  }
}
