### Changes since v1.0.3

**No more compiling while you drive.** The game moves its graphics work through many small programs. Until now each one was compiled when the game first needed it, often in the middle of a race. Setup now finds all of them on your disc and compiles them beforehand, 127 on the European disc used for the tests. That takes one to two minutes more. In a recorded evening from the title screen through a battle to saving the game, none was left to compile.

**A failed preparation no longer holds up every start.** If the step that plays the start of the game unseen failed or was interrupted, the game tried it again before every start, for up to 20 minutes. Now it starts at once and compiles the rest while you play. Running the setup again repeats the step. Starts from RecompLauncher were not affected.

**A clearer picture at every resolution.** The game draws two kinds of pictures in turn, and every second one sits half a line lower. The window laid them on top of each other at the same height, so edges and letters were double, even at 6x. What moved was visible twice, such as the running help text in the menus. Now each picture sits where it belongs, and only what stands still is mixed.

**The log says what a slow second was spent on.** If the game still stutters, please send the log from the `logs` folder. It names the disc, the graphics card, the compiler or the processor for each slow second.

**Not tried: the American disc.** I do not have the American edition (SLUS-20189), so the new setup step and the picture settings were tested with the European one. If setup cannot prepare every program on your disc, it says so and goes on, and the game compiles the rest while you play. The Japanese edition and the demo were not tried either.

**Display settings in the game.** Press **F1** and choose **Display settings**: full screen, window size, VSync, less input lag and a line with the speed. Your choice is kept in `keys.ini`. A choice in RecompLauncher or on the command line wins, and its line in the menu is then locked. Less input lag needs a computer with some speed to spare.

**On Windows, setup says how far a download is.** It shows the megabytes every five seconds, names the check of the build tools and says at the start how long the first setup usually takes. A slow connection looked like a program that hangs.

**Setup works in folders with square brackets,** such as `Games [PS2]`. It used to stop because it found no compiler.

**On Linux and macOS, closing the game now ends its compilers too.** The game translates some code while you play. If you closed it at such a moment, the compilers went on for a while and slowed down the computer.

**On Linux, setup deletes the old build tools** once the new ones are in place. They used to stay, about 1.5 GB each time setup had to install them again, for example after you moved the data folder.

Setup builds the game once more after this update, so keep the disc image at hand. Your memory card, keys and settings stay.
