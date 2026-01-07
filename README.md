## Overview

DroneNet is a decentralized drone flight registry system built on the Stacks blockchain using Clarity smart contracts. It provides a comprehensive platform for registering drones, managing flight plans, ensuring regulatory compliance, and maintaining safety standards for unmanned aerial vehicle operations.

## Features

### Core Functionality
- **Drone Registration**: Secure registration of drone operators and their aircraft
- **Flight Planning**: Create and manage flight plans with location and timing details
- **Compliance Tracking**: Ensure flights meet regulatory requirements and safety standards
- **Emergency Management**: Handle emergency situations and flight cancellations
- **Operator Certification**: Track pilot certifications and permissions

### Safety & Compliance
- **No-Fly Zone Enforcement**: Prevent flights in restricted airspace
- **Weather Integration**: Flight status updates based on weather conditions
- **Real-time Monitoring**: Track active flights and their status
- **Incident Reporting**: Record and manage flight incidents or violations

## Smart Contract Architecture

The system consists of one main contract:

- **drone-registry.clar**: Core contract managing all drone operations, registrations, and flight tracking

## Data Structures

### Drone Registration
- Operator principal (wallet address)
- Drone model and specifications
- Registration timestamp
- Compliance status

### Flight Plans
- Unique flight ID
- Origin and destination coordinates
- Scheduled departure/arrival times
- Flight status (planned, active, completed, cancelled)
- Associated drone and operator

### Safety Zones
- Geographic boundaries for restricted areas
- Zone types (airport, military, emergency)
- Active status and restrictions

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)

### Installation
1. Clone the repository
2. Navigate to the project directory
3. Run `clarinet check` to verify contract syntax
4. Run `clarinet test` to execute test suite

### Usage Examples

#### Register a Drone
```clarity
(contract-call? .drone-registry register-drone 
  "DJI-Mavic-3" 
  u2500  ;; max altitude in feet
  u45    ;; max speed in mph
)
```

#### Plan a Flight
```clarity
(contract-call? .drone-registry plan-flight
  u1     ;; drone-id
  {lat: 4012345, lon: -7398765}  ;; origin
  {lat: 4015432, lon: -7401234}  ;; destination  
  u1634567890    ;; departure timestamp
  u3600          ;; duration in seconds
)
```

#### Check Flight Status
```clarity
(contract-call? .drone-registry get-flight-status u1)
```

## Safety Features

- **Geofencing**: Automatic prevention of flights in restricted zones
- **Weather Alerts**: Integration with weather data for safety warnings  
- **Collision Avoidance**: Tracking of simultaneous flights in same area
- **Emergency Protocols**: Quick response procedures for incidents

## Compliance Standards

The system enforces compliance with:
- FAA regulations for drone operations
- Local airspace restrictions
- Safety altitude and distance requirements
- Operator certification requirements

## Contributing

1. Fork the repository
2. Create a feature branch
3. Run `clarinet check` to ensure contract validity
4. Submit a pull request with clear description

## Testing

Run the test suite:
```bash
clarinet test
```

Validate contract syntax:
```bash
clarinet check
```

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions, please open an issue in the GitHub repository.

---

**DroneNet** - Making drone operations safer and more compliant through blockchain technology.