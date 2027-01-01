### Changes since v1.0.3

**No more compiling while you drive.** The game moves its graphics work through many small programs. Until now each one was compiled when the game first needed it, often in the middle of a race. Setup now finds all of them on your disc and compiles them beforehand, 128 on the disc used for the tests. That takes one to two minutes more. In a recorded evening from the title screen through a battle to saving the game, none was left to compile.

**A slow disc drive no longer stops the game.** The game waited whenever a read from the disc image took long, for example while a hard disk woke up. Picture and sound stood still for that time. Another part of the program now reads the image, and the game goes on. In a test with a disk that fell asleep again and again, each pause lasted about 1.5 seconds before. Now none is longer than 0.1 seconds, and the sound never stops.

**A clearer picture at every resolution.** The game draws two kinds of pictures in turn, and every second one sits half a line lower. The window laid them on top of each other at the same height, so edges and letters were double, even at 6x. What moved was visible twice, such as the running help text in the menus. Now each picture sits where it belongs, and only what stands still is mixed.

**The log says what a slow second was spent on.** If the game still stutters, please send the log from the `logs` folder. It names the disc, the graphics card, the compiler or the processor for each slow second.

**Display settings in the game.** Press **F1** and choose **Display settings**: full screen, window size, VSync, less input lag and a line with the speed. Your choice is kept in `keys.ini`. A choice in RecompLauncher or on the command line wins, and its line in the menu is then locked. Less input lag needs a computer with some speed to spare.

**On Windows, setup says how far a download is.** It shows the megabytes every five seconds, names the check of the build tools and says at the start how long the first setup usually takes. A slow connection looked like a program that hangs.

**Setup works in folders with square brackets,** such as `Games [PS2]`. It used to stop because it found no compiler.

**On Linux and macOS, closing the game now ends its compilers too.** The game translates some code while you play. If you closed it at such a moment, the compilers went on for a while and slowed down the computer.

**On Linux, setup deletes the old build tools** once the new ones are in place. They used to stay, about 1.5 GB each time setup had to install them again, for example after you moved the data folder.

Setup builds the game once more after this update, so keep the disc image at hand. Your memory card, keys and settings stay.
