# Merkato - Ruby GTK4

A financial markets tracker for stocks, currencies, and cryptocurrencies.

This is a Ruby GTK4 port of the original Python/GTK4 Merkato application.

## Features

- **Real-time Market Data** - Fetches live stock prices from Yahoo Finance
- **Dual View Modes** - List view and Yahoo Finance-style heatmap
- **Smart Categorization** - Automatic organization by sector
- **Watchlist Management** - Add, remove, and persist your favorite stocks
- **Price Alerts** - Get notified when stocks reach your target price
- **Auto-refresh** - Updates every 60 seconds

## Requirements

- Ruby 3.1+
- GTK4 development libraries
- Libadwaita 1.x

### Installing Dependencies

**Fedora/RHEL:**
```bash
sudo dnf install gtk4-devel libadwaita-devel
```

**Ubuntu/Debian:**
```bash
sudo apt install libgtk-4-dev libadwaita-1-dev
```

**Arch Linux:**
```bash
sudo pacman -S gtk4 libadwaita
```

## Installation

1. Clone the repository:
```bash
git clone https://github.com/sheep-farm/merkato.git
cd merkato/ruby-gtk4
```

2. Install Ruby dependencies:
```bash
bundle install
```

## Running

```bash
./bin/merkato
```

Or with bundler:
```bash
bundle exec bin/merkato
```

## Usage

### Adding Stocks

Enter stock symbols in the search field (e.g., `AAPL, GOOGL, MSFT`) and press Enter or click "Add".

### Supported Markets

- US: AAPL, GOOGL, MSFT (no suffix)
- Brazil: PETR4.SA, VALE3.SA
- UK: HSBA.L
- Germany: SAP.DE
- Japan: 7203.T
- China: 600519.SS
- Crypto: BTC-USD, ETH-USD
- Forex: EURUSD=X

### Views

- **List View** - Detailed table with all stock information
- **Heatmap** - Color-coded visual grid (green = gains, red = losses)
- **Alerts** - Manage price alerts

### Keyboard Shortcuts

- `F5` - Refresh all stocks
- `Ctrl+Q` - Quit application

## License

GPL-3.0-or-later

Copyright 2025 Flavio de Vasconcellos Correa
