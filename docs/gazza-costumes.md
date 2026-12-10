# Gazza's seasonal costumes

Gazza dresses for the season by itself once his costumes are drawn. No code needs to change:
add a costumed picture to `Shared/Resources/Assets.xcassets` and it's used on its days.

## Naming

A costumed picture is named after the one it dresses, a dash, and the season:

    GazzaCleared-christmas
    GazzaConfident-halloween
    GazzaRevealEncore-carnevale

Any picture can be dressed, one at a time; where a season has no costume for a picture, the
usual one is drawn. Settings → Appearance offers "Gazza dresses for the season" (on unless
turned off) as soon as the first costume is in the catalogue.

| Season      | Name suffix  | Days                                                   |
|-------------|--------------|--------------------------------------------------------|
| Carnevale   | `-carnevale` | The ten days up to Shrove Tuesday (Easter − 56 … − 47) |
| Valentine's | `-valentine` | 14 February                                            |
| Easter      | `-easter`    | Good Friday to Easter Monday                           |
| Halloween   | `-halloween` | 25–31 October                                          |
| Christmas   | `-christmas` | 1–26 December                                          |
| New Year    | `-newyear`   | 31 December and 1 January                              |

## Drawing them

- Draw each costume at the same canvas size, pose and position as the picture it dresses: the
  pose portraits over the Up Next card (`GazzaReveal…`) are cropped by fixed measurements, so
  a costume that moves the head or beak breaks the speech line and the card's overlap.
- Keep the usual costume underneath (the espresso-and-gold pinstriped trousers with the red
  waistband; see `Brand/Finito/gazza-costume-studies`) and add to it: a Santa hat, a
  carnival mask, a bow tie. The bare legs stay reserved for the accidental reveals.
- Transparent background, as the other pictures.

## Drawn so far

Christmas: the three Up Next poses (`GazzaReveal…`), `GazzaEmptyTrousers`, `GazzaCleared`,
`GazzaBouquet`, `GazzaConductor`, `GazzaLounging` and `GazzaRescue`. The masters (in
`Brand/Finito/gazza-christmas` of the artwork folder) came at other canvas sizes; each was
fitted onto its usual picture's canvas, scaled so Gazza stands as tall and with his feet on
the same line, so the card's overlap and the speech line still meet him.

New Year: the same nine, in an ivory dinner jacket and bow tie, with a champagne coupe for
Encore and the seated `GazzaBouquet`. Masters are in `Brand/Finito/gazza-new-year`; the
seated ones are the `-left` versions, facing in from the right of the page. Fitted the same way.

## Trying one out

Launch with `-gazzaCostume christmas` (or any suffix above) to dress him whatever the date,
and `-gazzaCostume none` to keep him as he is.

The home-screen and watch widgets draw their own pictures and aren't dressed yet.
