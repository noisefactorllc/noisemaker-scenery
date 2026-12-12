<!-- repo-hero -->
<a href="https://noisemaker.graphics/"><img src="docs/hero.jpg" alt="Noisemaker Scenery — Portable effects for Foundry and Noisedeck" width="100%"></a>

<sub>Open source from <a href="https://noisefactor.io">Noise Factor</a> &middot; <a href="https://github.com/noisefactorllc">more projects</a></sub>

# Noisemaker Scenery

Looping worlds for [Noisemaker](https://noisemaker.graphics/). Each scene is a self-contained Portable starter with an animated camera, editable controls and shaders for WebGL 2 and WebGPU. Select a frame to explore its source.

<table>
  <tr>
    <td align="center"><a href="effects/dystopia/"><img src="docs/dystopia.jpg" alt="A broken stone ring above a scorched salt basin"><br>Dystopia</a></td>
    <td align="center"><a href="effects/shiny-black-forest/"><img src="docs/shiny-black-forest.jpg" alt="Luminous crystal crowns and violet sparks"><br>Shiny Black Forest</a></td>
    <td align="center"><a href="effects/periapsis/"><img src="docs/periapsis.jpg" alt="A star rising through the ice rings of a storm planet"><br>Periapsis</a></td>
  </tr>
  <tr>
    <td align="center"><a href="effects/cathedral-current/"><img src="docs/cathedral-current.jpg" alt="A translucent jellyfish suspended in shafts of sunlight"><br>Cathedral Current</a></td>
    <td align="center"><a href="effects/vermilion-passage/"><img src="docs/vermilion-passage.jpg" alt="Cranes crossing a red sun above a shrine"><br>Vermilion Passage</a></td>
    <td align="center"><a href="effects/crown-of-winter/"><img src="docs/crown-of-winter.jpg" alt="An illuminated citadel beneath the aurora"><br>Crown of Winter</a></td>
  </tr>
</table>

## Run a scene

If you have a scene ZIP, leave it zipped. If you downloaded the whole repository, extract it first and run this command from its root with Python 3.

```sh
python3 package.py
```

Choose a scene ZIP from `dist/`, such as `dist/periapsis.zip`. Each archive contains its own definition, shaders and MIT license.

- In [Foundry](https://foundry.noisedeck.app/), choose **File → import effect from zip…**, select the scene and click **Import**. Open **Effect → show parameters** to explore it or **Effect → edit in Noisedeck…** to use it in a composition.
- In [Noisedeck](https://noisedeck.app/), choose **File → import effect from zip…** and select the scene archive.

## Shape the loop

In Foundry, open **Effect → show dsl code**. The `let` declarations at the top of the program name the oscillators. Adjust their ranges to change the motion, or offset one oscillator to change when it peaks relative to the others.

| Scene | Try this | Inside the scene |
| --- | --- | --- |
| Dystopia | Widen `monumentPulse` to pull the terraces apart. Narrow `cameraDrift` to linger over one formation. | The [terrain field](effects/dystopia/glsl/fields.glsl) stores height and dust density. [Scene depth](effects/dystopia/glsl/dystopia.glsl) keeps the [ash](effects/dystopia/glsl/finish.glsl) behind the stone. |
| Shiny Black Forest | Open the crowns with `petalSpread`. Set `trailIntensity` to zero to isolate the sparks. | The [orbit pass](effects/shiny-black-forest/glsl/orbits.glsl) supplies earlier positions for [world-space trails](effects/shiny-black-forest/glsl/trails.glsl) among the [facets](effects/shiny-black-forest/glsl/reef.glsl). |
| Periapsis | Increase `stormShear` and watch the cloud bands curl at the boundary of each jet. | [Velocity advection](effects/periapsis/glsl/advect.glsl) and [pressure projection](effects/periapsis/glsl/project.glsl) drive the [clouds](effects/periapsis/glsl/giant.glsl). Rebuilding the flow from loop time lets you scrub the shot. |
| Cathedral Current | Shift `tendrilSweep` relative to `bellPulse` to change how the filaments follow the bell. | The [procession shader](effects/cathedral-current/glsl/procession.glsl) layers moving fish, translucent bells and luminous strands. |
| Vermilion Passage | Increase `birdFlight` to widen the cranes’ wings or `riverPulse` to swell the waterfalls. | [Mountain layers](effects/vermilion-passage/glsl/ranges.glsl), [shrine details](effects/vermilion-passage/glsl/shrine.glsl) and [water and petals](effects/vermilion-passage/glsl/finish.glsl) build a moving woodblock print. |
| Crown of Winter | Vary `ribbonTwist` and `lakeChop` to watch the aurora fold and scatter on the fjord. | A [cached curtain](effects/crown-of-winter/glsl/sheet.glsl) supplies the [sky](effects/crown-of-winter/glsl/sky.glsl). The [fjord](effects/crown-of-winter/glsl/fjord.glsl) reflects the same sky and citadel. |

## Work with the source

Each directory under [effects](effects/) contains a `definition.json` with the default program, controls, textures and pass order. The `program` field of each pass names its matching files in `glsl/` and `wgsl/`. Keep both implementations together when editing a pass. Run the packager again after editing the source.

## License

Copyright © 2026 Noise Factor LLC. Distributed under the [MIT License](LICENSE).
