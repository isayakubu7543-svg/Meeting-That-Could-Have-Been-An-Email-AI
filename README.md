# Meeting-That-Could-Have-Been-An-Email-AI

A decentralized smart contract system built on the Stacks blockchain that uses ML prediction models to evaluate meeting productivity and efficiency.

## Overview

This project implements a blockchain-based solution for analyzing meeting effectiveness using artificial intelligence. The system predicts which meetings could have been emails, measures productivity loss from context switching, and tracks common meeting inefficiencies.

## Features

### Core Functionality

- **Meeting Productivity Prediction**: ML model analyzes meeting parameters to predict actual information yield vs. time spent
- **Context Switching Analysis**: Calculates cognitive load and productivity damage from fragmented work schedules
- **Screen Share Efficiency Tracking**: Measures time wasted during technical difficulties
- **Audio Management Monitoring**: Tracks and chronicles "you're on mute" incidents

## Smart Contracts

### 1. context-switching-cognitive-load-damage
Calculates and tracks productivity lost when meetings interrupt deep work and flow states. This contract:
- Records meeting interruption events
- Calculates cognitive load impact scores
- Tracks cumulative productivity loss
- Provides analytics on context-switching patterns

### 2. let-me-share-my-screen-time-waste-index
Measures and records the efficiency losses during screen sharing sessions. This contract:
- Tracks screen share initiation attempts
- Measures duration of technical difficulties
- Calculates awkward silence intervals
- Generates time waste indexes per meeting

### 3. you-on-mute-incident-counter
Chronicles and analyzes audio management failures in virtual meetings. This contract:
- Records "you're on mute" incidents
- Tracks frequency per user and per meeting
- Analyzes patterns since 2020
- Provides incident statistics and trends

## Technical Architecture

Built on Stacks blockchain using Clarity smart contracts, this system ensures:
- **Immutability**: Meeting data and analytics are permanently recorded
- **Transparency**: All calculations and metrics are verifiable on-chain
- **Decentralization**: No single point of control or failure
- **Privacy**: User data is pseudonymous while maintaining accountability

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- Node.js and npm
- Git

### Installation

1. Clone the repository:
```bash
git clone https://github.com/isayakubu7543-svg/Meeting-That-Could-Have-Been-An-Email-AI.git
cd Meeting-That-Could-Have-Been-An-Email-AI
```

2. Install dependencies:
```bash
npm install
```

3. Run contract checks:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
```

## Development

### Project Structure

```
Meeting-That-Could-Have-Been-An-Email-AI/
├── contracts/                                    # Smart contracts
│   ├── context-switching-cognitive-load-damage.clar
│   ├── let-me-share-my-screen-time-waste-index.clar
│   └── you-on-mute-incident-counter.clar
├── tests/                                        # Contract tests
├── settings/                                     # Network configurations
├── Clarinet.toml                                # Clarinet configuration
└── package.json                                 # Node.js dependencies
```

### Running Tests

```bash
clarinet test
```

### Deployment

Contracts can be deployed to:
- **Devnet**: Local development network
- **Testnet**: Stacks testnet for testing
- **Mainnet**: Stacks mainnet for production

## Use Cases

1. **Meeting Optimization**: Organizations can use the data to optimize meeting schedules and reduce unnecessary meetings
2. **Productivity Analytics**: Track and improve team productivity by identifying meeting-related inefficiencies
3. **Remote Work Insights**: Analyze common remote meeting issues and implement targeted improvements
4. **Meeting Culture Reform**: Use transparent data to drive organizational change in meeting practices

## Data Privacy

All meeting data is recorded pseudonymously. Personal identifiable information is never stored on-chain. Users maintain control over their participation and data contribution.

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Open a Pull Request

## License

MIT License - See LICENSE file for details

## Contact

For questions, issues, or suggestions:
- Open an issue on GitHub
- Contact: isayakubu7543@gmail.com

## Acknowledgments

Built with:
- Stacks Blockchain
- Clarity Smart Contract Language
- Clarinet Development Tool

---

*This project aims to bring transparency and data-driven decision making to meeting culture through blockchain technology.*
