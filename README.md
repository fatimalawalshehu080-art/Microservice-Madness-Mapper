# Microservice-Madness-Mapper

Charts your evolution from monolith to 47 microservices that all need to talk to each other.

## Overview

Microservice-Madness-Mapper is a blockchain-based smart contract system built on the Stacks blockchain using Clarity. This project provides tools to track and analyze the complexity metrics of microservice architectures, helping teams understand the real costs of distributed systems.

## Description

This system tracks two critical metrics that emerge when transitioning from monolithic to microservice architectures:

1. **Distributed Debugging Nightmare Index** - Measures how many services you need to tail logs from to trace a single request
2. **Kubernetes YAML Line Counter** - Tracks when your config files have more lines than your application code

By immortalizing these metrics on the blockchain, teams can create transparent, immutable records of their architectural complexity over time.

## Smart Contracts

### distributed-debugging-nightmare-index.clar

This contract tracks the distributed debugging complexity metric. It allows:
- Recording the number of services involved in request tracing
- Tracking metrics over time for different projects
- Calculating average complexity scores
- Providing historical analysis of debugging complexity

Key features:
- Store debugging metrics per project and timestamp
- Query historical data for trend analysis
- Calculate average services-per-request ratios
- Support multiple concurrent projects

### kubernetes-yaml-line-counter.clar

This contract monitors configuration file complexity. It enables:
- Recording YAML configuration line counts
- Tracking application code line counts
- Calculating config-to-code ratios
- Identifying when configuration exceeds application code

Key features:
- Track YAML line counts per project
- Monitor application code line counts
- Calculate and store complexity ratios
- Alert when config exceeds code thresholds

## Architecture

The system consists of two independent smart contracts:
- No cross-contract calls or trait dependencies
- Each contract operates autonomously
- Simple, clean implementation focused on core functionality
- Built using Clarity for Stacks blockchain

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime packaged as a CLI
- Node.js and npm (for testing)
- Git

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Microservice-Madness-Mapper

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Usage

#### Deploy Contracts

```bash
clarinet deploy
```

#### Interact with Contracts

Use the Clarinet console to interact with deployed contracts:

```bash
clarinet console
```

## Development

### Project Structure

```
Microservice-Madness-Mapper/
├── contracts/
│   ├── distributed-debugging-nightmare-index.clar
│   └── kubernetes-yaml-line-counter.clar
├── tests/
│   ├── distributed-debugging-nightmare-index.test.ts
│   └── kubernetes-yaml-line-counter.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

### Testing

Run the test suite:

```bash
clarinet test
```

### Contract Validation

Validate contract syntax:

```bash
clarinet check
```

## Use Cases

1. **DevOps Teams**: Track infrastructure complexity over time
2. **Engineering Managers**: Quantify technical debt in microservice architectures
3. **Platform Engineers**: Monitor configuration sprawl
4. **Technical Leaders**: Make data-driven decisions about service decomposition

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

This project is open source and available under the MIT License.

## Contact

For questions and support, please open an issue in the GitHub repository.

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem.
