Jump in the Night Launcher

Open this folder as a Godot 4 project (project.godot) and run the main scene.

The home screen follows the supplied purple night-launcher reference: compact top bar with the NightMer × Dani J logo, a shorter game banner, dark cards, and violet accents. The supplied logo is cropped and its black backdrop is transparent so it blends into the launcher.

This package includes the GDScript and media assets from launcher_aggiornato.zip,
plus a minimal project file and scene because the supplied ZIP did not contain them.

The script retains the download integrity checks, staged installation, GitHub 403 message, and the Godot-version guard for pause/resume. Godot 4.6.2 lacks the HTTPRequest resume properties; there the button is Annulla and retry starts over.

The launcher still uses tar.exe for ZIP extraction and is intended for Windows 10/11. Visual appearance has not been run and checked inside Godot in this environment.
