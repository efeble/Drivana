# Drivana Smart Contract

A Clarity smart contract for managing ride-sharing payments between passengers and drivers on the Stacks blockchain. This contract provides a decentralized platform for tracking trips, managing earnings, and processing payments.

## Overview

The Drivana contract enables:
- **Passenger-Driver Relationships**: Passengers can register drivers and set per-mile rates
- **Trip Tracking**: Drivers can log completed trips with miles driven
- **Credit System**: Passengers can load STX credits for trip payments
- **Automated Payments**: Fair distribution of earnings based on miles and rates
- **Service Management**: Administrative controls for service operations

## Key Features

### 🚗 Driver Management
- Register new drivers with custom per-mile rates
- Suspend/reactivate drivers
- Track total miles driven and earnings
- Driver profile management

### 🧾 Trip Tracking
- Log individual trips with miles traveled
- Automatic fare calculation based on rates
- Trip payment status tracking
- Unique trip ID generation

### 💰 Payment System
- STX-based credit loading system
- Secure trip fare payments
- Credit withdrawal functionality
- Earnings accumulation tracking

### 🛡️ Security Features
- Access control for passenger-driver relationships
- Service-wide suspension capabilities
- Protection against duplicate records
- Insufficient funds validation

## Contract Structure

### Data Maps

#### `drivers`
Stores driver profiles and earnings data:
```clarity
{
    passenger: principal,          // Associated passenger
    per-mile-rate: uint,          // Rate per mile in STX
    total-miles-driven: uint,     // Cumulative miles
    total-earnings-accumulated: uint, // Total STX earned
    last-payout-height: uint,     // Last payment block height
    driver-active: bool           // Driver status
}
```

#### `ride-trips`
Records individual trip information:
```clarity
{
    trip-start-block: uint,       // Trip start block
    trip-end-block: uint,         // Trip end block
    miles-traveled: uint,         // Miles for this trip
    fare-earned: uint,            // Calculated fare in STX
    fare-paid: bool              // Payment status
}
```

#### `passenger-credits`
Manages passenger STX credit balances:
```clarity
{
    credit-balance: uint          // Available STX credits
}
```

## Function Reference

### Read-Only Functions

#### `get-driver-profile (driver principal)`
Returns complete driver profile information.
```clarity
(get-driver-profile 'SP1ABC...)
```

#### `get-trip-info (driver principal) (trip-id uint)`
Retrieves specific trip details.
```clarity
(get-trip-info 'SP1ABC... u1)
```

#### `get-passenger-credits (passenger principal)`
Returns passenger's current credit balance.
```clarity
(get-passenger-credits 'SP2DEF...)
```

#### `is-service-active`
Checks if the ride-sharing service is currently active.
```clarity
(is-service-active)
```

#### `calculate-trip-fare (per-mile-rate uint) (miles uint)`
Calculates fare for given rate and miles.
```clarity
(calculate-trip-fare u100 u5) ;; Returns u500
```

### Public Functions

#### `register-driver (driver principal) (per-mile-rate uint)`
**Caller**: Passenger  
**Purpose**: Register a new driver with specified per-mile rate

```clarity
;; Register driver with 100 STX per mile rate
(register-driver 'SP1DRIVER... u100)
```

**Requirements**:
- Service must be active
- Rate must be greater than 0
- Driver must not already be registered

#### `update-mile-rate (driver principal) (new-rate uint)`
**Caller**: Passenger (owner of driver)  
**Purpose**: Update driver's per-mile rate

```clarity
;; Update rate to 150 STX per mile
(update-mile-rate 'SP1DRIVER... u150)
```

#### `log-trip-miles (miles uint)`
**Caller**: Driver  
**Purpose**: Log completed trip miles

```clarity
;; Log 10 miles driven
(log-trip-miles u10)
```

**Returns**: Trip ID for the logged trip

#### `load-credits (amount uint)`
**Caller**: Passenger  
**Purpose**: Add STX credits for trip payments

```clarity
;; Load 1000 STX credits
(load-credits u1000)
```

**Note**: This function transfers STX from caller to contract

#### `pay-trip-fare (driver principal) (trip-id uint)`
**Caller**: Passenger  
**Purpose**: Pay driver for a specific trip

```clarity
;; Pay driver for trip ID 1
(pay-trip-fare 'SP1DRIVER... u1)
```

#### `suspend-driver (driver principal)`
**Caller**: Passenger (owner of driver)  
**Purpose**: Temporarily suspend driver

```clarity
(suspend-driver 'SP1DRIVER...)
```

#### `reactivate-driver (driver principal)`
**Caller**: Passenger (owner of driver)  
**Purpose**: Reactivate suspended driver

```clarity
(reactivate-driver 'SP1DRIVER...)
```

#### `withdraw-credits (amount uint)`
**Caller**: Passenger  
**Purpose**: Withdraw unused credits

```clarity
;; Withdraw 500 STX
(withdraw-credits u500)
```

### Administrative Functions

#### `suspend-service`
**Caller**: Service Administrator  
**Purpose**: Suspend entire service

#### `resume-service`
**Caller**: Service Administrator  
**Purpose**: Resume suspended service

## Usage Flow

### 1. Initial Setup
```clarity
;; 1. Passenger registers a driver
(register-driver 'SP1DRIVER... u100)

;; 2. Passenger loads credits
(load-credits u5000)
```

### 2. Trip Operations
```clarity
;; 3. Driver logs trip miles
(log-trip-miles u15) ;; Returns trip ID, e.g., u1

;; 4. Passenger pays for the trip
(pay-trip-fare 'SP1DRIVER... u1)
```

### 3. Management Operations
```clarity
;; Update driver rate
(update-mile-rate 'SP1DRIVER... u120)

;; Suspend driver if needed
(suspend-driver 'SP1DRIVER...)

;; Withdraw unused credits
(withdraw-credits u1000)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 400 | `err-admin-required` | Administrative privileges required |
| 401 | `err-driver-not-found` | Driver profile not found |
| 402 | `err-unauthorized-access` | Unauthorized access attempt |
| 403 | `err-invalid-fare` | Invalid fare amount (zero or negative) |
| 404 | `err-insufficient-credits` | Insufficient passenger credits |
| 405 | `err-duplicate-record` | Duplicate record creation attempt |
| 406 | `err-invalid-trip-time` | Invalid trip miles (zero or negative) |
| 407 | `err-transfer-failed` | STX transfer failed |

## Security Considerations

### Access Control
- Only passengers can manage their registered drivers
- Only drivers can log their own trip miles
- Administrative functions restricted to contract deployer

### Financial Security
- STX transfers use Stacks' native transfer functions
- Credit balances verified before payments
- No direct STX access without proper authorization

### Service Integrity
- Service-wide suspension capability for emergencies
- Driver status management prevents unauthorized trips
- Duplicate payment prevention

## Deployment Instructions

### Prerequisites
- Stacks wallet with STX for deployment
- Clarity development environment
- Access to Stacks blockchain (mainnet/testnet)

### Deployment Steps

1. **Deploy Contract**:
   ```bash
   clarinet deploy --network=testnet
   ```

2. **Verify Deployment**:
   ```clarity
   (is-service-active) ;; Should return true
   ```

3. **Set Up Initial Configuration**:
   - Service administrator is automatically set to deployer
   - Service starts in active state

## Integration Examples

### Web3 Frontend Integration
```javascript
// Register a driver
await contractCall({
  contractAddress: 'ST1...',
  contractName: 'rideshare-earnings',
  functionName: 'register-driver',
  functionArgs: [
    principalCV('SP1DRIVER...'),
    uintCV(100) // 100 STX per mile
  ],
});

// Load credits
await contractCall({
  contractAddress: 'ST1...',
  contractName: 'rideshare-earnings',
  functionName: 'load-credits',
  functionArgs: [uintCV(5000)], // 5000 STX
});
```

### Backend Integration
```javascript
// Check driver profile
const driverProfile = await readOnlyCall({
  contractAddress: 'ST1...',
  contractName: 'rideshare-earnings',
  functionName: 'get-driver-profile',
  functionArgs: [principalCV('SP1DRIVER...')],
});
```

## Testing

### Unit Tests
Run the included test suite:
```bash
clarinet test
```

### Manual Testing Scenarios
1. **Driver Registration Flow**
2. **Trip Logging and Payment**
3. **Credit Management**
4. **Error Handling**
5. **Administrative Functions**

## Contributing

1. Fork the repository
2. Create feature branch
3. Add tests for new functionality
4. Submit pull request