Wizard Movement Prototype, for Windows (64-bit)

No install needed: the game is the one file in this folder.

RUN IT
  Unzip the folder first, then double-click wizard-movement-prototype.exe.
  Windows may say "Windows protected your PC", because the game is not
  signed. Click "More info", then "Run anyway".

WHAT IT NEEDS
  - 64-bit Windows 10 or 11.
  - A graphics card with Direct3D 12 or Vulkan. Without them it switches
    to OpenGL by itself. To force OpenGL, run it from a terminal:
      wizard-movement-prototype.exe --rendering-driver opengl3

CONTROLS
  Click the window to capture the mouse.
  WASD, mouse .... move, look
  Space .......... jump; press again in the air to double jump
  Shift .......... sprint
  Ctrl or C ...... crouch; slide when moving fast
  E, right click . blink (2 charges)
  Spells ......... the keys are shown at the bottom left;
                   F2 and F5 switch between the crafting styles;
                   Esc > Controls rebinds any key
  Esc ............ menu: settings, spell kit, and the switch between
                   the time trial and the combat run
  R .............. restart the run
  H .............. show or hide the help panel
  F1 ............. live tuning sliders

SETTINGS AND LOGS
  %APPDATA%\Godot\app_userdata\Wizard Movement Prototype\
  (paste that into the File Explorer address bar)
  If the game won't start or crashes, logs\godot.log in that folder
  says why.
