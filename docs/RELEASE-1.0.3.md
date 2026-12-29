### Changes since v1.0.2

On Windows, when Direct3D 12 uses the older FXC shader compiler, startup now skips shaders for unused resolutions. Switching to another scale manually for the first time may take longer. Auto still prepares its fallback to 1×. DXC, Vulkan and Metal keep their existing behavior.

**A second start no longer takes the memory card away.** Whoever started the game again while it was already running got a second window. That window had no memory card, so nothing played there could be saved. Now the second start says that the game is already running.

**Setup shows how far it is in its last long step.** It plays the start of the game unseen and stood at 90 % the whole time. Now it names the picture it has reached.

**On Windows, ending the program ends everything with it.** Whoever ended only the EXE in the Task Manager left the setup or the game running in the background. Now they end together with it.
