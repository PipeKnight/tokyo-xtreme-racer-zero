### Changes since v1.0.3

**Display settings in the game.** Press **F1** and choose **Display settings**: full screen, window size, VSync, less input lag and a line with the speed. Your choice is kept in `keys.ini`. A choice in RecompLauncher or on the command line wins, and its line in the menu is then locked. Less input lag needs a computer with some speed to spare.

**On Windows, setup says how far a download is.** It shows the megabytes every five seconds, names the check of the build tools and says at the start how long the first setup usually takes. A slow connection looked like a program that hangs.

**Setup works in folders with square brackets,** such as `Games [PS2]`. It used to stop because it found no compiler.

**On Linux and macOS, closing the game now ends its compilers too.** The game translates some code while you play. If you closed it at such a moment, the compilers went on for a while and slowed down the computer.

**On Linux, setup deletes the old build tools** once the new ones are in place. They used to stay, about 1.5 GB each time setup had to install them again, for example after you moved the data folder.

Setup builds the game once more after this update, so keep the disc image at hand. Your memory card, keys and settings stay.
