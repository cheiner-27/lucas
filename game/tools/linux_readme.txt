Wizard Movement Prototype, for Linux (64-bit x86)

No install needed: the game is the one file in this folder.

RUN IT
  From a terminal in this folder:
    ./wizard-movement-prototype.x86_64
  "Permission denied"? Run: chmod +x wizard-movement-prototype.x86_64

WHAT IT NEEDS
  - 64-bit x86 Linux with glibc 2.28 or newer.
    Tested on Ubuntu 24.04 and Debian 10.
  - A graphics driver with Vulkan (current Mesa and NVIDIA drivers have it).
    Without Vulkan it switches to OpenGL by itself. To force OpenGL:
      ./wizard-movement-prototype.x86_64 --rendering-driver opengl3

CONTROLS
  Click the window to capture the mouse.
  WASD, mouse .... move, look
  Space .......... jump; press again in the air to double jump
  Shift .......... sprint
  Ctrl or C ...... crouch; slide when moving fast
  E .............. blink (2 charges)
  Spells ......... the keys are shown at the bottom left;
                   F2 and F5 switch between the crafting styles;
                   Esc > Controls rebinds any key
  Esc ............ menu: settings, spell kit, and the switch between
                   the time trial and the swarm sandbox
  R .............. restart the run
  H .............. show or hide the help panel
  F1 ............. live tuning sliders

SETTINGS AND LOGS
  ~/.local/share/godot/app_userdata/Wizard Movement Prototype/
  If the game won't start or crashes, logs/godot.log in that folder
  says why.
