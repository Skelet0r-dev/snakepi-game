# Assembly Snake

Snake for a Raspberry Pi Zero 2 W with the [Waveshare 1.3-inch LCD HAT, SKU 14972](https://www.waveshare.com/1.3inch-lcd-hat.htm). All runtime project code is GNU AArch64 assembly. It uses libc and Linux's SPI and GPIO device interfaces.

## Set up the Pi

1. Use 64-bit Raspberry Pi OS Lite. Check that `uname -m` prints `aarch64` and `getconf LONG_BIT` prints `64`.
2. Power off the Pi and attach the HAT to a populated 40-pin header. Enable SPI using `sudo raspi-config` under Interface Options and reboot if prompted.
3. Verify that `/dev/spidev0.0` and `/dev/gpiochip0` exist and that your account can access them. Close the vendor demo or any other program using the HAT before starting Snake.
4. Build and test on the Pi.

```sh
sudo apt update
sudo apt install build-essential
make
make check
./snake --diagnostic
./snake
```

The diagnostic displays a white border and red, green, and blue blocks. Press the joystick in all four directions and click its center. Confirm that each action prints its name in the terminal. Press Ctrl+C to exit. See the [Waveshare wiki](https://www.waveshare.com/wiki/1.3inch_LCD_HAT) for the factory demo and pinout.

## Play

At startup, move the joystick up or down to select **Start** or **Scoreboard**, then click the center to open it. Tilt the joystick to steer during play. Eat the orange food to grow and raise your score. Hitting a wall or the snake ends the round.

After a loss or a full-board win, use Up and Down to cycle the current initial through A–Z. Use Left and Right to move between letters. The cursor stops at either end. Click the center to advance, and click on the third letter to save.

The scoreboard lists every saved round from highest to lowest, with six entries per page. Use Up and Down to change pages and click to return to the menu. Scores are saved in `snake-scores.bin` in the game's working directory. Launch from the project directory to use the same table as the boot service. Ctrl+C exits a manually launched game.

## Source layout

- `src/main.S` manages the game states, joystick sampling, and 150 ms movement deadlines.
- `src/game.S` tracks the snake in a ring buffer and uses a cell occupancy array to check collisions.
- `src/render.S` draws the 20×18 board, three-digit score, and diagnostic pattern. During play it redraws only cells that changed.
- `src/lcd.S` configures the ST7789 and sends big-endian RGB565 rectangles in bounded SPI transfers.
- `src/gpio.S` requests Linux GPIO v2 lines for the joystick and LCD control signals.
- `src/arcade.S` draws the menu, initials entry, and scoreboard.
- `src/scores.S` loads and saves the persistent score table.

The game checks can also run under QEMU on a Linux development host with an AArch64 cross compiler and sysroot.

```sh
make clean
make CC=aarch64-linux-gnu-gcc
make check CC=aarch64-linux-gnu-gcc RUNNER='qemu-aarch64 -cpu cortex-a53 -L /usr/aarch64-linux-gnu'
```
