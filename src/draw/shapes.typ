#import "/src/coordinate.typ"
#import "/src/drawable.typ"
#import "/src/styles.typ"
#import "/src/path-util.typ"
#import "/src/util.typ"
#import "/src/vector.typ"
#import "/src/matrix.typ"
#import "/src/process.typ"
#import "/src/bezier.typ" as bezier_
#import "/src/hobby.typ" as hobby_
#import "/src/anchor.typ" as anchor_
#import "/src/mark.typ" as mark_
#import "/src/mark-shapes.typ" as mark-shapes_
#import "/src/polygon.typ" as polygon_
#import "/src/aabb.typ"

#import "transformations.typ": *
#import "styling.typ": *
#import "grouping.typ": *

/// Draws a circle or ellipse.
///
/// ```example
/// // Draw a circle with center (0, 0)
/// circle((0, 0))
/// ```
///
/// ```example
/// // Draw an ellipse
/// circle((2, 0), radius: (1, 0.5))
/// ```
///
/// ```example
/// let (a, b) = ((2, 1), (1, 1))
///
/// // Draw a circle with its center at (2, 1), going
/// // through point (1, 1)
/// circle(a, b)
///
/// // Show both points
/// set-style(content: (frame: "circle", padding: 1pt, fill: white))
/// content(a, [A]); content(b, [B])
/// ```
///
///
/// - ..points-style (coordinate, style): The position to place the circle on.
///   If given two coordinates, the distance between them is used as radius.
///   If given a single coordinate, the radius can be set via the `radius` (style)
///   argument.
/// - name (none,str):
/// - anchor (none, str):
///
/// === Styling
/// *Root*: `circle`
///
/// - radius (number, array) = 1: A number that defines the size of the circle's radius. Can also be set to a tuple of two numbers to define the radii of an ellipse, the first number is the `x` radius and the second is the `y` radius.
///
/// === Anchors
///   Supports border and path anchors. The `"center"` anchor is the default.
///
#let circle(..points-style, name: none, anchor: none) = {
  let style = points-style.named()
  let points = points-style.pos()
  assert(points.len() in (1, 2),
    message: "circle expects one or two points, got " + repr(points))
  assert(points.len() != 2 or "radius" not in style,
    message: "unexpected radius for circle constructed by two points")

  (ctx => {
    let (center, outer) = if points.len() == 1 {
      (points.at(0), none)
    } else {
      points
    }

    let (ctx, center) = coordinate.resolve(ctx, center)
    let style = styles.resolve(ctx.style, merge: style, root: "circle")

    // If we got two points, use the second one to calculate
    // the radius.
    let (rx, ry) = if outer != none {
      (ctx, outer) = coordinate.resolve(ctx, outer, update: false)
      (vector.dist(center, outer),) * 2
    } else {
      util.resolve-radius(style.radius).map(util.resolve-number.with(ctx))
    }
    let (cx, cy, cz) = center

    let drawables = drawable.ellipse(
      cx, cy, cz,
      rx, ry,
      fill: style.fill,
      stroke: style.stroke
    )

    let (transform, anchors) = anchor_.setup(
      (_) => center,
      ("center",),
      default: "center",
      name: name,
      offset-anchor: anchor,
      transform: ctx.transform,
      border-anchors: true,
      path-anchors: true,
      radii: (rx*2, ry*2),
      path: drawables,
    )

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawable.apply-transform(transform, drawables),
    )
  },)
}

/// Draws a circle through three coordinates.
///
/// ```example
/// let (a, b, c) = ((0, 0), (2, -0.5), (1, 1))
///
/// // Draw a circle through 3 points
/// circle-through(a, b, c, name: "c")
///
/// // Show the points
/// set-style(content: (frame: "circle", padding: 1pt, fill: white))
/// content(a, [A]); content(b, [B]); content(c, [C])
/// ```
///
/// - a (coordinate): Coordinate a.
/// - b (coordinate): Coordinate b.
/// - c (coordinate): Coordinate c.
/// - name (none,str):
/// - anchor (none,str):
/// - ..style (style):
///
/// === Styling
/// *Root*: `circle`
///
/// `circle-through` has the same styling as `circle` except for
/// `radius` as the circle's radius is calculated by the
/// given coordinates.
///
/// === Anchors
/// Supports the same anchors as `circle` as well as:
/// / a: Coordinate a
/// / b: Coordinate b
/// / c: Coordinate c
#let circle-through(a, b, c, name: none, anchor: none, ..style) = {
  assert.eq(style.pos(), (), message: "Unexpected positional arguments: " + repr(style.pos()))
  style = style.named()

  return (ctx => {
    let (ctx, a, b, c) = coordinate.resolve(ctx, a, b, c)

    let center = util.calculate-circle-center-3pt(a, b, c)

    let style = styles.resolve(ctx.style, merge: style, root: "circle")
    let (cx, cy, cz) = center
    let r = vector.dist(a, (cx, cy))

    let drawables = drawable.ellipse(
      cx, cy, 0,
      r, r,
      fill: style.fill,
      stroke: style.stroke
    )

    let (transform, anchors) = anchor_.setup(
      (anchor) => (
        center: center,
        a: a,
        b: b,
        c: c
      ).at(anchor),
      ("center", "a", "b", "c"),
      default: "center",
      name: name,
      offset-anchor: anchor,
      transform: ctx.transform,
      border-anchors: true,
      path-anchors: true,
      radii: (r*2, r*2),
      path: drawables,
    )

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawable.apply-transform(
        transform,
        drawables
      )
    )
  },)
}

/// Draws a circular segment.
///
/// ```example
/// arc((0,0), start: 45deg, stop: 135deg)
/// arc((0,-0.5), start: 45deg, delta: 90deg, mode: "CLOSE")
/// arc((0,-1), stop: 135deg, delta: 90deg, mode: "PIE")
/// ```
///
/// Note that two of the three angle arguments (`start`, `stop` and `delta`) must be set.
/// The current position `()` gets updated to the arc's end coordinate (anchor `arc-end`).
///
/// - position (coordinate): Position to place the arc at.
/// - start (auto,angle): The angle at which the arc should start. Remember that `0deg` points directly towards the right and `90deg` points up.
/// - stop (auto,angle): The angle at which the arc should stop.
/// - delta (auto,angle): The change in angle away start or stop.
/// - name (none,str):
/// - anchor (none, str):
/// - ..style (style):
///
/// == Styling
/// *Root*: `arc`\
/// - radius (number, array) = 1: The radius of the arc. An elliptical arc can be created by passing a tuple of numbers where the first element is the x radius and the second element is the y radius.
/// - mode (str) = "OPEN": The options are: `"OPEN"` no additional lines are drawn so just the arc is shown; `"CLOSE"` a line is drawn from the start to the end of the arc creating a circular segment; `"PIE"` lines are drawn from the start and end of the arc to the origin creating a circular sector.
/// - update-position (bool) = true: Update the current canvas position to the arc's end point (anchor `"arc-end"`). This overrides the default of `true`, that allows chaining of (arc) elements.
///
/// == Anchors
/// Supports border and path anchors.
/// / arc-start: The position at which the arc's curve starts, this is the default.
/// / arc-end: The position of the arc's curve end.
/// / arc-center: The midpoint of the arc's curve.
/// / center: The center of the arc, this position changes depending on if the arc is closed or not.
/// / chord-center: Center of chord of the arc drawn between the start and end point.
/// / origin: The origin of the arc's circle.
#let arc(
  position,
  start: auto,
  stop: auto,
  delta: auto,
  name: none,
  anchor: none,
  ..style,
) = {
  // Start, stop, delta check
  assert(
    (start, stop, delta).filter(it => { it == auto }).len() == 1,
    message: "Exactly two of three options start, stop and delta should be defined.",
  )

  // No extra positional arguments from the style sink
  assert.eq(
    style.pos(),
    (),
    message: "Unexpected positional arguments: " + repr(style.pos()),
  )
  let style = style.named()

  let start-angle = if start == auto { stop - delta } else { start }
  let stop-angle = if stop == auto { start + delta } else { stop }
  // Border angles can break if the angle is 0.
  assert.ne(start-angle, stop-angle, message: "Angle must be greater than 0deg")

  return (ctx => {
    let style = styles.resolve(ctx.style, merge: style, root: "arc")
    assert(style.mode in ("OPEN", "PIE", "CLOSE"))

    let (ctx, arc-start) = coordinate.resolve(ctx, position)
    let (rx, ry) = util.resolve-radius(style.radius).map(util.resolve-number.with(ctx))

    let (x, y, z) = arc-start
    let drawables = drawable.arc(
      ..arc-start,
      start-angle,
      stop-angle,
      rx,
      ry,
      stroke: style.stroke,
      fill: style.fill,
      mode: style.mode
    )

    let sector-center = (
      x - rx * calc.cos(start-angle),
      y - ry * calc.sin(start-angle),
      z
    )
    let arc-end = (
      sector-center.first() + rx * calc.cos(stop-angle),
      sector-center.at(1) + ry * calc.sin(stop-angle),
      z
    )
    let chord-center = vector.lerp(arc-start, arc-end, 0.5)
    let arc-center = (
      sector-center.first() + rx * calc.cos((stop-angle + start-angle)/2),
      sector-center.at(1) + ry * calc.sin((stop-angle + start-angle)/2),
      z
    )

    // Set the last position to arc-end
    if style.update-position {
      ctx.prev.pt = arc-end
    }

    // Center is calculated based on observations of tikz's circular sector and semi circle shapes.
    let center = if style.mode != "CLOSE" {
      // A circular sector's center anchor is placed half way between the sector-center and arc-center when the angle is 180deg. At 60deg it is placed 1/3 of the way between, this is mirrored at 300deg.
      vector.lerp(
        arc-center,
        sector-center,
        if (stop-angle + start-angle) > 180deg { (stop-angle + start-angle) } else { (stop-angle + start-angle) + 180deg } / 720deg
      )
    } else {
      // A semi circle's center anchor is placed half way between the sector-center and arc-center, so that is always `center` when the arc is closed. Otherwise the point at which compass anchors are calculated from will be outside the lines.
      vector.lerp(
        arc-center,
        chord-center,
        0.5
      )
    }

    let (transform, anchors) = anchor_.setup(
      anchor => (
        arc-start: arc-start,
        origin: sector-center,
        arc-end: arc-end,
        arc-center: arc-center,
        chord-center: chord-center,
        center: center,
      ).at(anchor),
      ("arc-center", "chord-center", "origin", "arc-start", "arc-end", "center"),
      default: "arc-start",
      name: name,
      offset-anchor: anchor,
      transform: ctx.transform,
      border-anchors: true,
      path-anchors: true,
      radii: (rx, ry), // Don't multiply as its not from the arc's center
      path: drawables
    )

    if mark_.check-mark(style.mark) {
      drawables = mark_.place-marks-along-path(ctx, style.mark, transform, drawables)
    } else {
      drawables = drawable.apply-transform(transform, drawables)
    }

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawables,
    )
  },)
}

/// Draws an arc that passes through three points a, b and c.
///
/// Note that all three points must not lie on a straight line, otherwise
/// the function fails.
///
/// ```example
/// let (a, b, c) = ((0, 1), (2, 2), (2, 0))
///
/// // Draw an arc through 3 points
/// arc-through(a, b, c)
///
/// // Show the points
/// set-style(content: (frame: "circle", padding: 1pt, fill: white))
/// content(a, [A]); content(b, [B]); content(c, [C])
/// ```
///
/// - a (coordinate): Start position of the arc
/// - b (coordinate): Position the arc passes through
/// - c (coordinate): End position of the arc
/// - name (none, str):
/// - ..style (style):
///
/// === Styling
/// *Root*: `arc` \
/// Uses the same styling as `arc`.
///
/// === Anchors
/// For anchors see `arc`.
///
#let arc-through(
  a,
  b,
  c,
  name: none,
  ..style,
) = get-ctx(ctx => {
  let (ctx, a, b, c) = coordinate.resolve(ctx, a, b, c)
  (a, b, c) = (a, b, c).map(pt => pt.map(calc.round.with(digits: matrix.precision)))

  assert(a.at(2) == b.at(2) and b.at(2) == c.at(2),
    message: "The z coordinate of all points must be equal, but is: " + repr((a, b, c).map(v => v.at(2))))

  // Calculate the circle center from three points or fails if all
  // three points are on one straight line.
  let center = util.calculate-circle-center-3pt(a, b, c)
  let radius = vector.dist(center, a)

  // Find the start and inner angle between a-center-c
  let start = vector.angle2(center, a)
  let delta = vector.angle(a, center, c)

  // Returns a negative number if pt is left of the line a-b,
  // if pt is right to a-b, a positive number is returned,
  // otherwise zero.
  let side-on-line(a, b, pt) = {
    let (x1, y1, ..) = a
    let (x2, y2, ..) = b
    let (x,  y, ..)  = pt
    return (x - x1) * (y2 - y1) - (y - y1) * (x2 - x1)
  }

  // Center & b     b is left,
  //  are left      center not
  //
  //    +-b-+          +-b-+
  //   /     \        /     \
  //  |   C   |    --a-------c--
  //   \     /        \  C  /
  // ---a---c---       +---+
  //
  // If b and C are on the same side of a-c, the arcs radius is >= 180deg,
  // otherwise the radius is < 180deg.
  let center-is-left = side-on-line(a, c, center) < 0
  let b-is-left = side-on-line(a, c, b) < 0

  // If the center and point b are on the same side of a-c,
  // the arcs delta must be > 180deg. Note, that delta is
  // the inner angle between a-center-c, so we need to calculate
  // the outer angle by subtracting from 360deg.
  if center-is-left == b-is-left {
    delta = 360deg - delta
  }

  // If b is left of a-c, swap a-c to c-a by using a negative delta
  if b-is-left {
    delta *= -1
  }

  return arc(
    a,
    start: start,
    delta: delta,
    radius: radius,
    anchor: "arc-start",
    name: name,
    ..style
  )
})

/// Draws a single mark pointing towards a target coordinate.
///
/// ```example
/// // Show a grid
/// grid((-1, -1), (1, 1), stroke: gray)
///
/// // Draw a mark with its tip at (0, 0) pointing to (1, 0)
/// mark((0, 0), (1, 0), symbol: ")>", scale: 4)
/// ```
///
/// ```example
/// // Show a grid
/// grid((-1, -1), (1, 1), stroke: gray)
///
/// // Draw a mark with its center at (0, 0) pointing to (1, 1)
/// mark((0, 0), (1, 1), symbol: ">>", anchor: "center", scale: 5)
/// ```
///
/// Note: To place a mark centered at the first coordinate (`from`) use
/// the marks `anchor: "center"` style.
///
/// - from (coordinate): The position to place the mark.
/// - to (coordinate,angle): The position or angle the mark should point towards.
/// - ..style (str,style): If the third positional argument is of type string, it is treated as mark name (e.g. `">"`) and overrules style keys such as `mark.symbol` or `mark.end`
///
/// == Styling
/// *Root*: `mark`
///
/// You can directly use the styling from mark styling.
#let mark(from, to, ..style) = {
  let symbol = if style.pos() != () {
    assert.eq(type(style.pos().at(0)), str,
      message: "Mark name must be of type string")
    style.pos().at(0)
  } else {
    none
  }

  assert(
    style.pos().len() <= 1,
    message: "Unexpected positional arguments: " + repr(style.pos()))

  let style = style.named()

  if type(to) == angle {
    // Construct a coordinate pointing (+1, 0) away from
    // `from`, rotated by the angle given.
    to = ((rel: (to, 1), to: from))
  }

  return (ctx => {
    let (ctx, ..pts) = coordinate.resolve(ctx, from, to)
    let style = styles.resolve(ctx.style, merge: style, root: "mark")

    style.end = if symbol != none {
      symbol
    } else {
      style.symbol
    }

    assert.ne(style.end, none,
      message: "Missing mark symbol! You need to pass a mark name to the mark element.")

    style.start = none
    style.symbol = none

    let (to, from) = (..pts)
    from = vector.sub(to, vector.sub(from, to))

    // Place marks and adjust segments
    let drawables = drawable.line-strip((from, to))
    if mark_.check-mark(style) {
      drawables = mark_.place-marks-along-path(ctx, style, ctx.transform, drawables, add-path: false)
    } else {
      drawables = drawable.apply-transform(ctx.transform, drawables)
    }

    return (
      ctx: ctx,
      drawables: drawables,
    )
  },)
}

// Find the intersection between line a-b next to b
// if no intersection could be found, return a.
#let _line-element-intersection(ctx, elem, a, b) = {
  // Vectors a and b are not transformed yet, but the vectors of the
  // drawable are.
  let (ta, tb) = util.apply-transform(ctx.transform, a, b)

  let pts = ()
  for d in elem.at("drawables", default: ()).filter(d => d.type == "path") {
    pts += intersection.line-path(ta, tb, d)
  }
  return if pts == () {
    a
  } else {
    // Find the nearest point
    let pt = util.sort-points-by-distance(tb, pts).first()

    // Reverse the transformation
    return util.revert-transform(ctx.transform, pt)
  }
}

// Set up the anchors of a line (see `_line-impl`).
#let _line-setup-anchors(pts, drawables, close, name, transform) = {
  let pt-anchors = for (i, pt) in pts.enumerate() {
    (("pt-" + str(i)): pt)
  }

  anchor_.setup(
    name => {
      if name == "centroid" {
        return polygon_.simple-centroid(pts)
      } else if name.starts-with("pt-") {
        return pt-anchors.at(name)
      }
    },
    if close != none { ("centroid", ..pt-anchors.keys()) } else { pt-anchors.keys() },
    default: if close != none { "centroid" },
    name: name,
    transform: transform,
    path-anchors: true,
    path: drawables
  )
}

#let _line-lazy-anchors(pts, drawables, close, name, transform, ..args) = {
  _line-setup-anchors(pts, drawables, close, name, transform).at(1)(..args)
}

#let _ident4 = matrix.ident(4)

#let _line-impl(pts, style, close, name, ctx) = {
  let has-resolver = type(ctx.resolve-coordinate) == array and ctx.resolve-coordinate.len() > 0
  let style = styles.resolve(ctx.style, merge: style, root: "line")

  // Inlined `mark_.check-mark(style.mark)` and check for plain numeric
  // coordinates (which can not refer to elements).
  let mark = style.mark
  let fast = not has-resolver and (mark == none or (
    mark.at("start", default: none) == none and
    mark.at("end", default: none) == none and
    mark.at("symbol", default: none) == none))
  if fast {
    for c in pts {
      if type(c) != array or c.len() < 2 or c.len() > 3 {
        fast = false
        break
      }
      for v in c {
        let t = type(v)
        if t != float and t != int {
          fast = false
          break
        }
      }
    }
  }

  // Fast path: Equivalent to the general path below, but avoids most
  // function calls. Loops are used instead of closures (e.g. `map`), as
  // closure calls are comparatively expensive.
  if fast {
    // Resolve coordinates (equivalent to `coordinate.resolve`).
    let resolved = ()
    for (x, y, ..z) in pts {
      resolved.push((float(x), float(y), float(z.at(0, default: 0))))
    }
    let pts = resolved
    ctx.prev.pt = pts.last()

    // Build the normalized path (equivalent to `drawable.path`).
    let origin = pts.first()
    let raw = ()
    for pt in pts.slice(1) {
      raw.push(("l", pt))
    }
    if close and origin != pts.last() {
      raw.push(("l", origin))
    }
    // Filter out zero-length lines (see `path-util.normalize`).
    let segments = ()
    let prev = origin
    for seg in raw {
      if seg.at(1) != prev {
        segments.push(seg)
      }
      prev = seg.at(1)
    }
    let path = (
      type: "path",
      segments: ((origin, close, segments),),
      fill: style.fill,
      fill-rule: style.fill-rule,
      stroke: style.stroke,
      tags: (),
    )

    let transform = ctx.transform
    let (transform, anchors) = if name != none {
      _line-setup-anchors(pts, path, close, name, transform)
    } else {
      // Anchors are only queried if the element is named; compute them lazily.
      (if transform == none { matrix.ident(4) } else { transform },
       _line-lazy-anchors.with(pts, path, close, name, transform))
    }

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      // Equivalent to `drawable.apply-transform(transform, path)`, but skips
      // the call for the (common) identity transform.
      drawables: if transform == none or transform == _ident4 {
        (path,)
      } else {
        drawable.apply-transform(transform, path)
      },
    )
  }

  let first-elem = pts.first()
  let first-is-elem = type(first-elem) == str and not first-elem.contains(".")

  let last-elem = pts.last()
  let last-is-elem = type(last-elem) == str and not last-elem.contains(".")

  let (ctx, ..pts) = coordinate.resolve(ctx, ..pts)

  // If the first/last element, test for intersection
  // of that element and a line from the two first/last coordinates of this
  // line strip.
  if first-is-elem {
    let elem = ctx.nodes.at(first-elem)
    pts.first() = _line-element-intersection(ctx, elem, ..pts.slice(0, 2))
  }
  if last-is-elem {
    let elem = ctx.nodes.at(last-elem)
    pts.last() = _line-element-intersection(ctx, elem, ..pts.slice(-2).rev())
  }

  let drawables = drawable.path(
    (path-util.make-subpath(pts.first(), pts.slice(1).map(pt => ("l", pt)), closed: close),),
    fill: style.fill,
    fill-rule: style.fill-rule,
    stroke: style.stroke,
  )

  // Get bounds
  let (transform, anchors) = _line-setup-anchors(pts, drawables, close, name, ctx.transform)

  // Place marks and adjust segments
  if mark_.check-mark(style.mark) {
    drawables = mark_.place-marks-along-path(ctx, style.mark, transform, drawables)
  } else {
    drawables = drawable.apply-transform(transform, drawables)
  }

  return (
    ctx: ctx,
    name: name,
    anchors: anchors,
    drawables: drawables,
  )
}

/// Draws a line, more than two points can be given to create a line-strip.
///
/// ```example
/// // Draw a line between two points
/// line((0, 0), (1.5, 1))
/// ```
///
/// ```example
/// // Draw a line between more than two points
/// line((0, 0), (1, 0.5), (2, -0.5), (3, 0))
/// ```
///
/// ```example
/// // Draw a polygon using `close: true`
/// line((0, 0), (0, 1), (1, 2), (2, 1), (2,0), close: true)
/// ```
///
/// If the first or last coordinates are given as the name of an element,
/// that has a `"default"` anchor, the intersection of that element's border
/// and a line from the first or last two coordinates given is used as coordinate.
/// This is useful to span a line between the borders of two elements. Note, that passing
/// strings bypasses custom resolvers when trying to find elements!
///
/// ```example
/// circle((1,2), radius: .5, name: "a")
/// rect((2,1), (rel: (1,1)), name: "b")
/// line("a", "b")
/// ```
/// - ..pts-style (coordinate,style): Positional two or more coordinates to draw lines between. Accepts style key-value pairs.
/// - close (bool): If true, the line-strip gets closed to form a polygon
/// - name (none,str):
///
/// == Styling
/// *Root:* `line`
///
/// Supports mark styling.
///
/// == Anchors
///   Supports path anchors.
///   / centroid: The centroid anchor is calculated for _closed non self-intersecting_ polygons if all vertices share the same z value.
#let line(..pts-style, close: false, name: none) = {
  // Extra positional arguments from the pts-style sink are interpreted as coordinates.
  let pts = pts-style.pos()
  let style = pts-style.named()

  assert(pts.len() >= 2, message: "Line must have a minimum of two points")

  return (_line-impl.with(pts, style, close, name),)
}

/// Draws a regular polygon.
///
/// ```example
/// set-style(polygon: (radius: 0.65))
///
/// polygon((0, 0), 3, angle: 90deg)
/// polygon((1.5,0), 5)
/// polygon((3, 0), 7)
/// ```
///
/// - origin (coordinate): Coordinate to draw the polygon at
/// - sides (int): Number of sides of the polygon (>= 3)
/// - angle (angle) = 0deg: Angle angle to rotate the polygon arround its origin
/// - name (none, str):
///
/// == Styling
/// *Root*: `polygon`
/// - radius (number) = 1: Radius of the polygon
#let polygon(origin, sides, angle: 0deg, name: none, anchor: none, ..style) = {
  assert(type(sides) == int and sides >= 3,
    message: "Invalid number of sides: " + repr(sides))

  let style = style.named()
  return (ctx => {
    let anchors = ()

    let style = styles.resolve(ctx.style, merge: style, root: "polygon")

    let (ctx, origin) = coordinate.resolve(ctx, origin)
    let (rx, ry) = util.resolve-radius(style.radius).map(util.resolve-number.with(ctx))

    let points = range(0, sides).map(i => {
      let alpha = angle + 360deg / sides * i
      vector.add(origin, (calc.cos(alpha) * rx, calc.sin(alpha) * ry, 0))
    })

    let drawables = drawable.line-strip(
      points,
      close: true,
      fill: style.fill,
      stroke: style.stroke)

    let edge-anchors = range(0, sides).map(i => "edge-" + str(i))
    let corner-anchors = range(0, sides).map(i => "corner-" + str(i))

    let (transform, anchors) = anchor_.setup(
      name => {
        return if name == "center" or name == "default" {
          origin
        } else if name in edge-anchors {
          let idx = edge-anchors.position(item => item == name)
          vector.lerp(
            points.at(idx),
            points.at(idx + 1, default: points.first()),
            .5)
        } else if name in corner-anchors {
          let idx = corner-anchors.position(item => item == name)
          points.at(idx)
        }
      },
      ("center",) + edge-anchors + corner-anchors,
      name: name,
      transform: ctx.transform,
      path-anchors: false,
      border-anchors: true,
      radii: (rx*2, ry*2),
      path: drawables,
      offset-anchor: anchor,
      default: "center",
    )

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawable.apply-transform(transform, drawables),
    )
  },)
}


/// Draws a n-pointed star.
///
/// ```example
/// set-style(n-star: (radius: 0.65))
///
/// n-star((0, 0), 5)
///
/// // An 8-pointed star, rotated
/// n-star((1.5, 0), 8, angle: 11.25deg)
///
/// // A 6-pointed star showing its inner hexagon
/// n-star((3, 0), 6, show-inner: true)
/// ```
///
/// - origin (coordinate): Coordinate to draw the star's center at.
/// - sides (int): Number of points of the star (>= 3).
/// - angle (angle) = 0deg: Angle to rotate the star around its origin.
/// - name (none, str): An optional name to identify the shape.
///
/// == Styling
/// Root: nstar
///
/// - radius (number): The radius of the star's outer points.
/// - inner-radius (number,ratio): The radius (if of type ratio, relative to the outer radius) of the star's inner points of the star's inner points.
/// - show-inner (bool) = false: If true, also draws the inner polygon connecting the star's inner points.
/// - fill (color, gradient): The fill color for the star.
/// - stroke (color, thickness, ...): The stroke for the star and the inner polygon.
#let n-star(origin, sides, angle: 0deg, name: none, anchor: none, ..style) = {
  assert(type(sides) == int and sides >= 3,
    message: "Invalid number of sides: " + repr(sides))

  let style = style.named()
  return (ctx => {
    let anchors = ()

    let style = styles.resolve(ctx.style, merge: style, root: "n-star")
    if type(style.radius) == array {
      panic("n-star: Expected a single radius, got an array. Note: You can pass the inner radius as `inner-radius:` to n-star.")
    }

    let (ctx, origin) = coordinate.resolve(ctx, origin)
    let outer-radius = util.resolve-number(ctx, style.radius)
    let inner-radius = if type(style.inner-radius) == ratio {
      outer-radius * style.inner-radius / 100%
    } else {
      util.resolve-number(ctx, style.inner-radius)
    }

    let angle-step = 360deg / sides

    let point-pairs = range(0, sides).map(i => {
      let inner-angle = angle + i * angle-step
      let inner-point = vector.add(origin, (
        calc.cos(inner-angle) * inner-radius,
        calc.sin(inner-angle) * inner-radius,
        0
      ))
      let outer-angle = inner-angle + angle-step / 2
      let outer-point = vector.add(origin, (
        calc.cos(outer-angle) * outer-radius,
        calc.sin(outer-angle) * outer-radius,
        0
      ))

      (inner-point, outer-point)
    })
    let points = point-pairs.join()

    let drawables = {
      let main_shape = drawable.line-strip(
        points,
        close: true,
        fill: style.fill,
        stroke: style.stroke,
      )
      if style.show-inner {
        let inner_shape = drawable.line-strip(
          point-pairs.map(pair => pair.at(0)),
          close: true,
          fill: style.fill,
          stroke: style.stroke,
        )
        (main_shape, inner_shape)
      } else {
        main_shape
      }
    }

    let edge-anchors = range(0, sides * 2).map(i => "edge-" + str(i))
    let corner-anchors = range(0, sides * 2).map(i => "corner-" + str(i))

    let (transform, anchors) = anchor_.setup(
      name => {
        return if name == "center" or name == "default" {
          origin
        } else if name in edge-anchors {
          let idx = edge-anchors.position(item => item == name)
          vector.lerp(
            points.at(idx),
            points.at(idx + 1, default: points.first()),
            .5)
        } else if name in corner-anchors {
          let idx = corner-anchors.position(item => item == name)
          points.at(idx)
        }
      },
      ("center",) + edge-anchors + corner-anchors,
      name: name,
      transform: ctx.transform,
      path-anchors: false,
      border-anchors: true,
      radii: (outer-radius * 2, outer-radius * 2),
      path: (drawables),
      offset-anchor: anchor,
      default: "center",
    )

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawable.apply-transform(transform, drawables),
    )
  },)
}

/// Draws a grid between two coordinates
///
/// ```example
/// // Draw a grid
/// grid((0,0), (2,2))
///
/// // Draw a smaller blue grid
/// grid((1,1), (2,2), stroke: blue, step: .25)
/// ```
///
/// - from (coordinate): The top left of the grid
/// - to (coordinate): The bottom right of the grid
/// - name (none,str):
/// - ..style (style):
///
/// == Styling
/// *Root*: `grid`
/// - step (number, array, dictionary) = 1: Distance between grid lines. A distance of $1$ means to draw a grid line every $1$ length units in x- and y-direction. If given a dictionary with `x` and `y` keys or a tuple, the step is set per axis.
/// - shift (number, array, dictionary) = 0: Offset of the grid lines. Supports an array of the form `(x, y)` or a dictionary of the form `(x: <number>, y: <number>)`.
/// - help-lines (bool) = false: If true, force the stroke style to `gray + 0.2pt`
///
/// == Anchors
///   Supports border anchors.
#let grid(from, to, name: none, ..style) = {
  assert.eq(style.pos(), (), message: "Unexpected positional arguments: " + repr(style.pos()))
  style = style.named()

  return (ctx => {
    let (ctx, from, to) = coordinate.resolve(ctx, from, to)

    (from, to) = {
      let pairs = ((from.at(0), to.at(0)), (from.at(1), to.at(1)), (from.at(2), from.at(2)))
      (
        pairs.map(e => calc.min(..e)),
        pairs.map(e => calc.max(..e))
      )
    }

    let style = styles.resolve(ctx.style, merge: style, root: "grid", base: (
      step: 1,
      stroke: auto,
      help-lines: false,
    ))
    if style.help-lines {
      style.stroke = 0.2pt + gray
    }

    let (x-step, y-step) = if type(style.step) == dictionary {
      (style.step.at("x", default: 1), style.step.at("y", default: 1))
    } else if type(style.step) == array {
      style.step
    } else {
      (style.step, style.step)
    }.map(util.resolve-number.with(ctx))

    let (from-x, from-y, ..) = from
    let (to-x, to-y, ..) = to

    // Resolve shift parameter
    let shift = style.at("shift", default: 0)
    if type(shift) == dictionary {
      shift = (shift.at("x", default: 0), shift.at("y", default: 0))
    }
    let (shift-x, shift-y) = if type(shift) == array {
      style.shift.map(util.resolve-number.with(ctx))
    } else {
      (shift, shift).map(util.resolve-number.with(ctx))
    }

    let x-steps = if x-step != 0 {
      // Calculate offset start position based on shift
      let start-x = from-x + calc.rem(shift-x, x-step)
      // Adjust range to account for shift
      let count = int((to.at(0) - start-x) / x-step) + 1
      range(count).map(x => {
        return (x * x-step) + start-x
      }).filter(x => x >= from-x and x <= to-x)
    } else { () }

    let y-steps = if y-step != 0 {
      // Calculate offset start position based on shift
      let start-y = from-y + calc.rem(shift-y, y-step)
      // Adjust range to account for shift
      let count = int((to.at(1) - start-y) / y-step) + 1
      range(count).map(y => {
        return (y * y-step) + start-y
      }).filter(y => y >= from-y and y <= to-y)
    } else { () }


    let drawables = ()

    let low-x = x-steps.first()
    let high-x = x-steps.last()
    let low-y = y-steps.first()
    let high-y = y-steps.last()

    // Draw inner grid lines (vertical and horizontal)
    drawables += x-steps.slice(1, -1).map(x => drawable.line-strip(
      ((x, from-y), (x, to-y)), stroke: style.stroke))
    drawables += y-steps.slice(1, -1).map(y => drawable.line-strip(
      ((from-x, y), (to-x, y)), stroke: style.stroke))

    // Draw outer border lines as connected path when corners touch
    let outer-lines = (
      ((from-x, low-y), (to-x, low-y)),
      ((high-x, from-y), (high-x, to-y)),
      ((to-x, high-y), (from-x, high-y)),
      ((low-x, to-y), (low-x, from-y)),
    ).map(s => s.map(pt => pt.map(calc.round.with(digits: 6))))

    let at-border = (
      low-x == from-x,
      low-y == from-y,
      high-x == to-x,
      high-y == to-y,
    )

    let outer-strips = ()
    for i in range(0, 4) {
      let i = calc.rem(i, 4)

      let added = false
      for j in range(0, outer-strips.len()) {
        if outer-strips.at(j).last() == outer-lines.at(i).first() {
          outer-strips.at(j).push(outer-lines.at(i).last())
          added = true
          break
        } else if outer-strips.at(j).first() == outer-lines.at(i).last() {
          outer-strips.at(j).insert(0, outer-lines.at(i).first())
          added = true
          break
        }
      }

      if not added {
        outer-strips.push(outer-lines.at(i))
      }
    }

    // Connect first and last strip, if the touch
    if outer-strips.len() > 1 and outer-strips.last().last() == outer-strips.first().first() {
      outer-strips.last() += outer-strips.first()
      outer-strips.remove(0)
    }

    drawables += outer-strips.map(s => drawable.line-strip(
      s, stroke: style.stroke, close: at-border.all(v => v)))

    let center = vector.lerp(from, to, .5)
    let (transform, anchors) = anchor_.setup(
      _ => center,
      ("center",),
      name: name,
      transform: ctx.transform,
      border-anchors: true,
      radii: (vector.dist(center, from) * 2,) * 2,
      path: drawable.line-strip(
        (from, (from.first(), to.at(1), 0), to, (to.first(), from.at(1), 0)),
        close: true)
    )

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawable.apply-transform(
        transform,
        drawables
      )
    )
  },)
}

// Checks whether `body` is an equation, either directly or wrapped in one or
// more text elements.
#let _is-equation-content(body) = {
  if type(body) != type([]) {
    return false
  }

  if body.func() == math.equation {
    return true
  }

  // A text style wraps its content in a `styled` element. Unwrap these
  // elements so equations such as `text(size: 20pt, $x$)` are detected too.
  let fields = body.fields()
  if "child" in fields and "styles" in fields {
    return _is-equation-content(fields.child)
  }

  false
}

#let _measure-equation(ctx, equation) = {
  // Use the actual glyph bounds as the text's top and bottom edges.
  let bounded = text(
    top-edge: "bounds",
    bottom-edge: "bounds",
    equation,
  )

  let size = std.measure(bounded)

  // Let the y-coordinates of the baseline, bounds top,
  // and bounds bottom be: 0, A, and -D, respectively:
  //
  //   bounds top      ─────┬─────  y = A
  //                        │
  //   baseline        ─────┼─────  y = 0
  //                        │
  //   bounds bottom   ─────┴─────  y = -D
  //
  // So A and D are the signed ascent and descent respectively. And we have
  //
  //   total-height = A + D =: H
  //
  // Either A or D may be negative when the baseline lies outside the bounds.
  let total-height = size.height

  // Use probes of size P > H on both sides of the baseline:
  //
  //   up-probe top       ─────┬─────  y = P
  //                           │ P
  //   baseline           ─────┼─────  y = 0
  //                           │ P
  //   down-probe bottom  ─────┴─────  y = -P
  //
  let probe-size = total-height + 1pt

  let up-probe = box(
    width: 0pt,
    height: probe-size,
    baseline: 0pt,
  )

  let down-probe = box(
    width: 0pt,
    height: probe-size,
    baseline: probe-size,
  )

  // bounded equation bounds = [-D, A]
  // down-probe bounds       = [-P, 0]
  // up-probe bounds         = [ 0, P]
  // height([a,b] ∪ [c,d]) = max(b,d) - min(a,c)

  // combine bounded equation and up-probe
  // h↑ = max(A, P) - min(-D, 0) = max(A, P) + max(D, 0)
  let up-height = std.measure(box[#box(bounded)#up-probe]).height

  // combine bounded equation and down-probe
  // h↓ = max(A, 0) - min(-D, -P) = max(A, 0) + max(D, P)
  let down-height = std.measure(box[#box(bounded)#down-probe]).height

  // Recover the signed ascent A.
  //
  // If A >= 0, then D <= A + D = H < P, so the downward probe
  // extends below the equation and:
  //
  //   down-height = h↓ = max(A, 0) + max(D, P) = A + P
  //   A = h↓ - P
  //
  // If A < 0, then D = H - A > 0 and we have:
  //
  //   up-height = h↑ = max(A, P) + max(D, 0) = P + D = P + H - A
  //   A = P + H - h↑
  //
  // Criterion: h↑ - h↓ > H <=> A < 0
  // Proof:
  // - If A < 0, h↑ - h↓ = min(P, D) > H.
  // - If A >= 0, h↑ - h↓ = -min(P, A) or (H - 2A) <= H.

  let ascent = if up-height - down-height > total-height {
    probe-size + total-height - up-height
  } else {
    down-height - probe-size
  }
  let descent = total-height - ascent
  let unit = calc.abs(ctx.length)

  return (
    body: bounded,
    width: size.width / unit,
    ascent: ascent / unit,
    descent: descent / unit,
  )
}

/// Positions Typst content in the canvas. Note that the content itself is not transformed only its position is.
///
/// ```example
/// content((0,0), [Hello World!])
/// ```
/// To put text on a line you can let the function calculate the angle between its position and a second coordinate by passing it to `angle`:
///
/// ```example
/// line((0, 0), (3, 1), name: "line")
/// content(
///   ("line.start", 50%, "line.end"),
///   angle: "line.end",
///   padding: .1,
///   anchor: "south",
///   [Text on a line]
/// )
/// ```
///
/// ```example
/// // Place content in a rect between two coordinates
/// content(
///   (0, 0),
///   (2, 2),
///   box(
///     par(justify: false)[This is a long text.],
///     stroke: 1pt,
///     width: 100%,
///     height: 100%,
///     inset: 1em
///   )
/// )
/// ```
///
/// - ..args-style (coordinate, content, style): When one coordinate is given as a positional argument, the content will be placed at that position. When two coordinates are given as positional arguments, the content will be placed inside a rectangle between the two positions. All named arguments are styling and any additional positional arguments will panic.
/// - angle (angle,coordinate): Rotates the content by the given angle. A coordinate can be given to rotate the content by the angle between it and the first coordinate given in `args`. This effectively points the right hand side of the content towards the coordinate. This currently exists because Typst's rotate function does not change the width and height of content.
/// - anchor (none, str):
/// - name (none, str):
///
/// == Styling
/// *Root*: `content`
/// - padding (number, dictionary) = 0: Sets the spacing around content. Can be a single number to set padding on all sides or a dictionary to specify each side specifically. The dictionary follows Typst's `pad` function: https://typst.app/docs/reference/layout/pad/
/// - frame (str, none) = none: Sets the frame style. Can be {{none}}, `"rect"` or `"circle"` and inherits the `stroke` and `fill` style.
/// - auto-scale (bool): If `true`, apply current canvas scaling to the content. Defaults to `false`.
/// - wrap (function, none) = none: A function to apply the content body to. Must return content. Example: `text.with(red)` to wrap every content element in a `text(red, <body>)` element.
///
/// == Anchors
/// Supports border anchors, the default anchor is set to *center*.
/// / mid: Content center, from baseline to top bounds
/// / mid-east: Content center extended to the east
/// / mid-west: Content center extended to the west
/// / base: Horizontally centered baseline of the content
/// / base-east: Baseline height extended to the east
/// / base-west: Baseline height extended to the west
/// / text: Position at the content start on the baseline of the content
#let content(
    ..args-style,
    angle: 0deg,
    anchor: none,
    name: none,
  ) = {
  let (args, style) = (args-style.pos(), args-style.named())

  let (a, b, body) = if args.len() == 2 {
    args.insert(1, auto)
    args
  } else if args.len() == 3 {
    args
  } else {
    panic("Expected 2 or 3 positional arguments, got " + str(args.len()))
  }

  return (ctx => {
    let style = styles.resolve(ctx.style, merge: style, root: "content")
    let padding = util.map-dict(util.as-padding-dict(style.padding), (_, v) => {
      util.resolve-number(ctx, v)
    })

    let body = if "wrap" in style and type(style.wrap) == function {
      (style.wrap)(body)
    } else {
      body
    }
    let is-equation = _is-equation-content(body)

    let (ctx, a) = coordinate.resolve(ctx, a)
    let b = b
    let auto-size = b == auto
    if not auto-size {
      (ctx, b) = coordinate.resolve(ctx, b)
    }

    let angle = if type(angle) != std.angle {
      let (_, c) = coordinate.resolve(ctx, angle)
      vector.angle2(util.apply-transform(ctx.transform, a),
                    util.apply-transform(ctx.transform, c))
    } else {
      angle
    }

    // Optionally scale content with current canvas scaling
    if style.auto-scale == true {
      let sx = vector.len(matrix.column(ctx.transform, 0))
      let sy = vector.len(matrix.column(ctx.transform, 1))

      body = std.scale(x: sx * 100%, y: sy * 100%, body, reflow: true)
    }

    let equation-metrics = if is-equation {
      _measure-equation(ctx, body)
    }

    // Compute the baseline offset. Equations need a probe because Typst's text
    // edge measurements do not expose their baseline correctly.
    let baseline-offset = if equation-metrics != none {
      equation-metrics.descent
    } else {
      let (_, line-baseline-height) = util.measure(ctx, text(top-edge: "cap-height", bottom-edge: "baseline",
        [ #show linebreak: [ ]; #body]))
      let (_, line-bounds-height) = util.measure(ctx, text(top-edge: "cap-height", bottom-edge: "bounds",
        [ #show linebreak: [ ]; #body]))
      line-bounds-height - line-baseline-height
    }

    let layout-body = if equation-metrics != none {
      equation-metrics.body
    } else {
      text(top-edge: "cap-height", bottom-edge: "baseline", body)
    }

    // Size of the bounding box
    let (content-width, content-height, ..) = if auto-size {
      if equation-metrics != none {
        (equation-metrics.width, equation-metrics.ascent)
      } else {
        util.measure(ctx, layout-body)
      }
    } else {
      vector.sub(b, a)
    }

    let bounds-width = calc.abs(content-width)
    let bounds-height = calc.abs(content-height + baseline-offset)
    let content-width = calc.abs(content-width)

    let width = calc.max(0, bounds-width + padding.left + padding.right)
    let height = calc.max(0, bounds-height + padding.top + padding.bottom)

    let anchors = {
      let w = width / 2
      let h = height / 2

      let bounds-center = if auto-size {
        a
      } else {
        vector.lerp(a, b, .5)
      }

      // Only the center anchor gets transformed. All other anchors
      // must be calculated relative to the transformed center!
      bounds-center = matrix.mul4x4-vec3(ctx.transform,
        vector.as-vec(bounds-center, init: (0, 0, 0)))

      let rotate-z(v, angle) = {
        let (x, y, _) = v
        v.at(0) = x * calc.cos(angle) - y * calc.sin(angle)
        v.at(1) = x * calc.sin(angle) + y * calc.cos(angle)
        return v
      }

      let east-dir = rotate-z((1, 0, 0), angle)
      let north-dir = rotate-z((0, 1, 0), angle)
      let east-scaled = vector.scale(east-dir, +w)
      let west-scaled = vector.scale(east-dir, -w)
      let north-scaled = vector.scale(north-dir, +h)
      let south-scaled = vector.scale(north-dir, -h)

      let north = vector.add(bounds-center, north-scaled)
      let south = vector.add(bounds-center, south-scaled)
      let east = vector.add(bounds-center, east-scaled)
      let west = vector.add(bounds-center, west-scaled)
      let north-east = vector.add(bounds-center, vector.add(north-scaled, east-scaled))
      let north-west = vector.sub(bounds-center, vector.add(south-scaled, east-scaled))
      let south-east = vector.add(bounds-center, vector.add(south-scaled, east-scaled))
      let south-west = vector.sub(bounds-center, vector.add(north-scaled, east-scaled))

      let base = vector.add(south,
        vector.scale(north-dir, padding.bottom + baseline-offset))
      let mid = vector.lerp(
        vector.sub(north, vector.scale(north-dir, padding.top)),
        base,
        0.5)
      let base-east = vector.add(base, east-scaled)
      let base-west = vector.add(base, west-scaled)
      let text = vector.add(base, vector.scale(east-dir, -content-width / 2))
      let mid-east = vector.add(mid, east-scaled)
      let mid-west = vector.add(mid, west-scaled)

      (
        center: bounds-center,
        mid: mid,
        mid-east: mid-east,
        mid-west: mid-west,
        base: base,
        base-east: base-east,
        base-west: base-west,
        text: text,
        north: north,
        north-east: north-east,
        north-west: north-west,
        south: south,
        south-east: south-east,
        south-west: south-west,
        east: east,
        west: west,
      )
    }

    let frame-stroke = if style.frame != none {
      style.stroke
    }
    let frame-fill = if style.frame != none {
      style.fill
    }

    let rect-shape = drawable.apply-tags(
      drawable.line-strip(
        (anchors.north-west, anchors.north-east,
         anchors.south-east, anchors.south-west),
        close: true,
        stroke: frame-stroke,
        fill: frame-fill,
      ),
      drawable.TAG.content-frame,
    )

    let frame-shape = if style.frame in (none, "rect") {
      rect-shape
    } else if style.frame == "circle" {
      let (x, y, z) = util.calculate-circle-center-3pt(anchors.north-west, anchors.south-west, anchors.south-east)
      let r = vector.dist((x, y, z), anchors.north-west)
      drawable.apply-tags(drawable.ellipse(
        x, y, z,
        r, r,
        stroke: frame-stroke,
        fill: frame-fill,
      ), drawable.TAG.content-frame)
    }

    // Shape used for path & border-anchors. Defaults
    // to "rect" if the content frame is unset.
    let anchor-shape = if frame-shape != none {
      frame-shape
    } else {
      rect-shape
    }

    let (aabb-width, aabb-height, ..) = aabb.size(aabb.aabb(
      (anchors.north-west, anchors.north-east,
       anchors.south-west, anchors.south-east)))

    let drawables = ()
    if frame-shape != none {
      drawables.push(frame-shape)
    }

    // Because of precision problems with some fonts (e.g. "Source Sans 3")
    // we need to round the block sizes up. Otherwise, unwanted hyphenation
    // gets introduced.
    let round-up(v, digits: 8) = {
      calc.ceil(v * calc.pow(10, digits)) / calc.pow(10, digits)
    }

    drawables.push(
      drawable.content(
        anchors.center,
        aabb-width,
        aabb-height,
        frame-shape.segments,
        std.rotate(-angle,
          reflow: true,
          origin: center + horizon,
          block(
            width: round-up(width) * ctx.length,
            height: round-up(height) * ctx.length,
            inset: (
              top: padding.at("top", default: 0) * ctx.length,
              left: padding.at("left", default: 0) * ctx.length,
              bottom: padding.at("bottom", default: 0) * ctx.length,
              right: padding.at("right", default: 0) * ctx.length,
            ),
            layout-body
          )
        )
      )
    )

    let (transform, anchors) = anchor_.setup(
      anchor => {
        if type(anchor) == str {
          anchors.at(anchor)
        }
      },
      anchors.keys(),
      default: if auto-size { "center" } else { "north-west" },
      offset-anchor: anchor,
      transform: none, // Content does not get transformed, see the calculation of anchors.
      name: name,
      path-anchors: anchor-shape != none,
      border-anchors: anchor-shape != none,
      path: anchor-shape,
      radii: (calc.max(width, height) * 2, calc.max(width, height) * 2),
    )

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawable.apply-transform(
        transform,
        drawables
      )
    )
  },)
}

/// Draws a rectangle between two coordinates.
/// ```example
/// // Draw a rect from A(0, 0) to B(1, 1)
/// rect((0, 0), (1, 1))
///
/// // Show the points
/// set-style(content: (frame: "circle", padding: 1pt, fill: white))
/// content((0, 0), [A]); content((1, 1), [B])
/// ```
///
/// ```example-vertical
/// rect((0,0), (rel: (1,1)), radius: 0)
/// rect((2,0), (rel: (1,1)), radius: 25%)
/// rect((4,0), (rel: (1,1)), radius: (north: 50%))
/// rect((6,0), (rel: (1,1)), radius: (north-east: 50%))
/// rect((8,0), (rel: (1,1)), radius: (south-west: 0, rest: 50%))
/// rect((10,0), (rel: (1,1)), radius: (rest: (20%, 50%)))
/// ```
///
/// == Styling
/// *Root*: `rect`
///
/// - a (coordinate): Coordinate of the bottom left corner of the rectangle.
/// - b (coordinate): Coordinate of the top right corner of the rectangle. You can draw a rectangle with a specified width and height by using relative coordinates for this parameter `(rel: (width, height))`.
/// - name (none,str):
/// - anchor (none, str):
/// - ..style (style):
/// - radius (number,ratio,dictionary) = 0: The rectangle's corner radius. If set to a single number, that radius is applied to all four corners of the rectangle. If passed a dictionary you can set the radii per corner. The following keys support either a type:number, type:ratio or an array of type:number or type:ratio for specifying a different x- and y-radius: `north`, `east`, `south`, `west`, `north-west`, `north-east`, `south-west` and `south-east`. To set a default value for remaining corners, the `rest` key can be used.
///   Ratio values are relative to the rectangle's width and height.
///
/// == Anchors
///   Supports border and path anchors. It's default is the `"center"` anchor.
///
#let rect(a, b, name: none, anchor: none, ..style) = {
  // No extra positional arguments from the style sink
  assert.eq(
    style.pos(),
    (),
    message: "Unexpected positional arguments: " + repr(style.pos()),
  )
  let style = style.named()

  return (
    ctx => {
      let ctx = ctx
      let (ctx, a, b) = coordinate.resolve(ctx, a, b)
      assert(a.at(2) == b.at(2),
        message: "Both rectangle points must have the same z value.")
      (a, b) = {
        let lo = (
          calc.min(a.at(0), b.at(0)),
          calc.min(a.at(1), b.at(1)),
          calc.min(a.at(2), b.at(2)),
        )
        let hi = (
          calc.max(a.at(0), b.at(0)),
          calc.max(a.at(1), b.at(1)),
          calc.max(a.at(2), b.at(2)),
        )
        (lo, hi)
      }

      let style = styles.resolve(ctx.style, merge: style, root: "rect")
      let (x1, y1, z1) = a
      let (x2, y2, z2) = b

      let size = (calc.abs(x2 - x1), calc.abs(y2 - y1))
      let (north-west: nw, north-east: ne,
           south-west: sw, south-east: se) = util.as-corner-radius-dict(ctx, style.radius, size)

      let no-radius = style.radius == none or style.radius == 0
      let drawables = if no-radius {
        let segments = ()
        // Four corner points for a non-rounded rectangle:
        //
        //   p0-----p3
        //   |       |
        //   |       |
        //   p1-----p2
        //
        let p0 = (x1, y2, z1)
        let p1 = (x1, y1, z1)
        let p2 = (x2, y1, z1)
        let p3 = (x2, y2, z1)
        drawable.line-strip((p0, p1, p2, p3), fill: style.fill, stroke: style.stroke, close: true)
      } else {
        let z = z1

        // Compute two corner points offset by radius from origin pt.
        //
        //   x radius * a
        //    |----|
        // --p1←--pt  ---
        //         |   | y radius * b
        //         ↓   |
        //         p2 ---
        //         |
        //
        // parameters a and b function as direction vectors in which
        // direction the resulting points p1 and p2 should get offset to.
        //
        // The point pt is the corner point of the non-rounded rectangle.
        // If the radius is zero, we can just return that point for both
        // new corners.
        let get-corner-pts(radius, pt, a, b) = {
          let (rx, ry) = radius
          if rx > 0 or ry > 0 {
            let (xa, ya) = a
            let (xb, yb) = b
            (vector.add(pt, (xa * rx, ya * ry)),
             vector.add(pt, (xb * rx, yb * ry)))
          } else {
            (pt, pt)
          }
        }

        // Get segments for arc between start- and stop angle, starting
        // at point. If radius is zero for both axes, x and y, nothing
        // gets returned.
        //
        // s----p0/
        //      p1
        //       |
        //       e
        //
        // Returns a cubic bezier curve between s and e
        // with the control points pointing from s in direction
        // p0 * radius and from e in direction p1 * radius.
        // The bezier approximates a 90 degree arc.
        let corner-arc(radius, s, e, p0, p1) = {
          let (rx, ry) = radius
          if rx > 0 or ry > 0 {
            let m = 0.551784
            let p0 = (p0.at(0) * m * rx,
                      p0.at(1) * m * ry)
            let p1 = (p1.at(0) * m * rx,
                      p1.at(1) * m * ry)
            ("c", vector.add(s, p0), vector.add(e, p1), e)
          }
        }

        // Compute all eight corner points:
        //
        //    p1-------p2
        //   / |       | \
        // p0--+       +--p3
        //  |             |
        // p7--+       +--p4
        //   \ |       | /
        //    p6-------p5
        //
        // If a corner has radius (0,0), both of its
        // corner points are the same. See the comment on get-corner-pts
        // on how the corners get computed.
        let (p0, p1) = get-corner-pts(nw, (x1, y2, z), ( 0,-1), ( 1, 0))
        let (p2, p3) = get-corner-pts(ne, (x2, y2, z), (-1, 0), ( 0,-1))
        let (p4, p5) = get-corner-pts(se, (x2, y1, z), ( 0, 1), (-1, 0))
        let (p6, p7) = get-corner-pts(sw, (x1, y1, z), ( 1, 0), ( 0, 1))

        let segments = ()
        segments.push(corner-arc(nw, p1, p0, (-1,0), (0, 1)))
        if p0 != p7 { segments.push(("l", p7)) }
        segments.push(corner-arc(sw, p7, p6, (0,-1), (-1,0)))
        if p6 != p5 { segments.push(("l", p5)) }
        segments.push(corner-arc(se, p5, p4, (1, 0), (0,-1)))
        if p4 != p3 { segments.push(("l", p3)) }
        segments.push(corner-arc(ne, p3, p2, (0, 1), (1, 0)))
        if p2 != p1 { segments.push(("l", p1)) }

        drawable.path(((p1, true, segments.filter(s => s != none)),),
          fill: style.fill, stroke: style.stroke)
      }

      // Calculate border anchors
      let center = vector.lerp(a, b, .5)
      let (width, height, ..) = size
      let (transform, anchors) = anchor_.setup(
        _ => center,
        ("center",),
        default: "center",
        name: name,
        offset-anchor: anchor,
        transform: ctx.transform,
        border-anchors: true,
        path-anchors: true,
        radii: (width * 2, height * 2),
        path: drawables,
      )

      return (
        ctx: ctx,
        name: name,
        anchors: anchors,
        drawables: drawable.apply-transform(transform, drawables),
      )
    },
  )
}

/// Draws a quadratic or cubic bezier curve
///
/// ```example
/// let (a, b, c) = ((0, 0), (2, 0), (1, 1))
/// bezier(a, b, c)
///
/// set-style(content: (frame: "circle", padding: 1pt, fill: white))
/// content(a, [A]); content(b, [B]); content(c, [C])
/// ```
///
/// ```example
/// let (a, b, c, d) = ((0, 0), (2, 0), (.5, -1), (1.5, 1))
/// bezier(a, b, c, d)
///
/// set-style(content: (frame: "circle", padding: 1pt, fill: white))
/// content(a, [A]); content(b, [B]); content(c, [C]); content(d, [D])
/// ```
///
/// - start (coordinate): Start position
/// - end (coordinate): End position (last coordinate)
/// - name (none,str):
/// - ..ctrl-style (coordinate,style): The first two positional arguments are taken as cubic bezier control points, where the first is the start control point and the second is the end control point. One control point can be given for a quadratic bezier curve instead. Named arguments are for styling.
///
/// == Styling
/// *Root* `bezier`
///
/// Supports marks.
///
/// == Anchors
/// Supports path anchors.
/// / ctrl-n: nth control point where n is an integer starting at 0
///
#let bezier(start, end, ..ctrl-style, name: none) = {
  // Extra positional arguments are treated like control points.
  let (ctrl, style) = (ctrl-style.pos(), ctrl-style.named())

  // Control point check
  let len = ctrl.len()
  assert(
    len in (1, 2),
    message: "Bezier curve expects 1 or 2 control points. Got " + str(len),
  )
  let coordinates = (start, ..ctrl, end)

  return (
    ctx => {
      let (ctx, start, ..ctrl, end) = coordinate.resolve(ctx, ..coordinates)

      if ctrl.len() == 1 {
        (start, end, ..ctrl) = bezier_.quadratic-to-cubic(start, end, ..ctrl)
      }

      let style = styles.resolve(ctx.style, merge: style, root: "bezier")
      let drawables = drawable.path(
        (path-util.make-subpath(start, (("c", ..ctrl, end),)),),
        fill: style.fill,
        fill-rule: style.fill-rule,
        stroke: style.stroke,
      )

      let (transform, anchors) = anchor_.setup(
        anchor => (
          ctrl-0: ctrl.at(0),
          ctrl-1: ctrl.at(1),
        ).at(anchor),
        ("ctrl-0", "ctrl-1"),
        default: "start",
        name: name,
        transform: ctx.transform,
        path-anchors: true,
        path: drawables,
      )

      if mark_.check-mark(style.mark) {
        drawables = mark_.place-marks-along-path(ctx, style.mark, transform, drawables)
      } else {
        drawables = drawable.apply-transform(transform, drawables)
      }

      return (
        ctx: ctx,
        name: name,
        anchors: anchors,
        drawables: drawables,
      )
    },
  )
}

/// Draws a cubic bezier curve through a set of three points.
/// See `bezier` for style and anchor details.
///
/// ```example
/// let (a, b, c) = ((0, 0), (1, 1), (2, -1))
/// bezier-through(a, b, c, name: "curve")
///
/// // Show the computed control points: 1 and 2
/// set-style(content: (frame: "circle", padding: 1pt, fill: white))
/// content(a, [A]); content(b, [B]); content(c, [C])
/// content("curve.ctrl-1", [2]); content("curve.ctrl-0", [1])
/// ```
///
/// - start (coordinate): The position to start the curve.
/// - pass-through (coordinate): The position to pass the curve through.
/// - end (coordinate): The position to end the curve.
/// - name (none,str):
/// - ..style (style):
#let bezier-through(start, pass-through, end, name: none, ..style) = {
  assert.eq(style.pos(), (), message: "Unexpected positional arguments: " + repr(style.pos()))
  style = style.named()

  return (ctx => {
    let (ctx, start, pass-through, end) = coordinate.resolve(ctx, start, pass-through, end)

    let (start, end, ..control) = bezier_.cubic-through-3points(start, pass-through, end)

    return bezier(start, end, ..control, ..style, name: name).first()(ctx)
  },)
}

/// Draws a Catmull-Rom curve through a set of points.
///
/// ```example
/// catmull((0,0), (1,1), (2,-1), (3,0), tension: .4, stroke: blue)
/// catmull((0,0), (1,1), (2,-1), (3,0), tension: .5, stroke: red)
/// ```
///
/// - ..pts-style (coordinate,style): Positional arguments should be coordinates that the curve should pass through. Named arguments are for styling.
/// - close (bool): Closes the curve with a straight line between the start and end of the curve.
/// - name (none,str):
///
/// == Styling
/// *Root*: `catmull`
///
/// Supports marks.
///
/// - tension (float) = 0.5: How tight the curve should fit to the points. The higher the tension the less curvy the curve.
///
/// == Anchors
/// Supports path anchors.
/// / pt-n: The nth given position (0 indexed so "pt-0" is equal to "start")
#let catmull(..pts-style, close: false, name: none) = {
  let (pts, style)  = (pts-style.pos(), pts-style.named())

  assert(pts.len() >= 2, message: "Catmull-rom curve requires at least two points. Got " + repr(pts.len()) + " instead.")

  return (ctx => {
    let (ctx, ..pts) = coordinate.resolve(ctx, ..pts)
    let style = styles.resolve(ctx.style, merge: style, root: "catmull")

    let curves = bezier_.catmull-to-cubic(
      pts,
      style.tension,
      close: close)

    let drawables = drawable.path(
      ((curves.first().first(), close, curves.map(((s, e, c1, c2)) => ("c", c1, c2, e))),),
      fill: style.fill,
      fill-rule: style.fill-rule,
      stroke: style.stroke)

    let (transform, anchors) = {
      let named-anchors = for (i, pt) in pts.enumerate() {
        (("pt-" + str(i)): pt)
      }
      anchor_.setup(
        anchor => named-anchors.at(anchor),
        named-anchors.keys(),
        name: name,
        default: "start",
        transform: ctx.transform,
        path-anchors: true,
        path: drawables,
      )
    }

    if mark_.check-mark(style.mark) {
      drawables = mark_.place-marks-along-path(ctx, style.mark, transform, drawables)
    } else {
      drawables = drawable.apply-transform(transform, drawables)
    }

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawables,
    )
  },)
}

/// Draws a Hobby curve through a set of points.
///
/// ```example
/// hobby((0, 0), (1, 1), (2, -1), (3, 0), omega: 0, stroke: blue)
/// hobby((0, 0), (1, 1), (2, -1), (3, 0), omega: 1, stroke: red)
/// ```
///
/// - ..pts-style (coordinate,style): Positional arguments are the coordinates to use to draw the curve with, a minimum of two is required. Named arguments are for styling.
/// - tb (auto,array): Incoming tension at `pts.at(n+1)` from `pts.at(n)` to `pts.at(n+1)`. The number given must be one less than the number of points.
/// - ta (auto, array): Outgoing tension at `pts.at(n)` from `pts.at(n)` to `pts.at(n+1)`. The number given must be one less than the number of points.
/// - close (bool): Closes the curve with a proper smooth curve between the start and end of the curve.
/// - name (none,str):
///
/// == Styling
/// *Root* `hobby`
///
/// Supports marks.
/// - omega (array) = (1, 1): A tuple of floats that describe how curly the curve should be at each endpoint. When the curl is close to zero, the spline approaches a straight line near the endpoints. When the curl is close to one, it approaches a circular arc.
///
/// == Anchors
/// Supports path anchors.
/// / pt-n: The nth given position (0 indexed, so "pt-0" is equal to "start")
#let hobby(..pts-style, ta: auto, tb: auto, close: false, name: none) = {
  let (pts, style)  = (pts-style.pos(), pts-style.named())

  assert(pts.len() >= 2, message: "Hobby curve requires at least two points. Got " + repr(pts.len()) + " instead.")

  return (ctx => {
    let (ctx, ..pts) = coordinate.resolve(ctx, ..pts)
    let style = styles.resolve(ctx.style, merge: style, root: "hobby")

    let curves = hobby_.hobby-to-cubic(
      pts,
      ta: ta,
      tb: tb,
      omega: style.omega,
      close: close)

    let drawables = drawable.path(
      ((curves.first().first(), close, curves.map(((s, e, c1, c2)) => ("c", c1, c2, e))),),
      fill: style.fill,
      fill-rule: style.fill-rule,
      stroke: style.stroke)

    let (transform, anchors) = {
      let a = for (i, pt) in pts.enumerate() {
        (("pt-" + str(i)): pt)
      }
      anchor_.setup(
        anchor => {
          if type(anchor) == str and anchor in a {
            return a.at(anchor)
          }
        },
        a.keys(),
        name: name,
        default: "start",
        transform: ctx.transform,
        path-anchors: true,
        path: drawables,
      )
    }

    if mark_.check-mark(style.mark) {
      drawables = mark_.place-marks-along-path(ctx, style.mark, transform, drawables)
    } else {
      drawables = drawable.apply-transform(transform, drawables)
    }

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawables,
    )
  },)
}

/// Create a new path with each element used as sub-paths.
/// This can be used to create paths with holes.
///
/// Unlike `merge-path`, this function groups the shapes as sub-paths
/// instead of concatenating them into a single continuous path.
///
/// ```example
/// compound-path({
///   rect((-1, -1), (1, 1))
///   circle((0, 0), radius: .5)
/// }, fill: blue, fill-rule: "even-odd")
/// ```
///
/// == Anchors
/// / *centroid*: Centroid of the _closed and non self-intersecting_ shape. Only exists if `close` is true.
///   Supports path anchors and shapes where all vertices share the same z-value.
///
/// - body (elements): Elements with paths to be merged together.
/// - name (none,str):
/// - ..style (style):
#let compound-path(body, name: none, ..style) = {
  assert.eq(style.pos().len(), 0,
    message: "compound-path: Unexpected positional arguments")

  let style = style.named()
  return (
    ctx => {
      let subpaths = ()
      for element in util.resolve-body(ctx, body) {
        let r = process.element(ctx, element)
        if r != none and "drawables" in r {
          ctx = r.ctx

          subpaths += drawable.filter-tagged(r.drawables, drawable.TAG.debug)
            .map(d => d.segments).join()
        }
      }

      assert.ne(subpaths, (),
        message: "compound-path must at least contain one element!")

      let (_, first-path-closed, _) = subpaths.first()

      let style = styles.resolve(ctx.style, merge: style)
      let drawables = drawable.path(
        fill: style.fill, fill-rule: style.fill-rule, stroke: style.stroke,
        subpaths)

      let (transform, anchors) = anchor_.setup(
        name => {
          if name == "centroid" {
            return polygon_.simple-centroid(polygon_.from-subpath(
              subpaths.first()))
          }
        },
        if first-path-closed != none { ("centroid",) } else { () },
        name: name,
        transform: none,
        path-anchors: true,
        path: drawables,
      )

      return (
        ctx: ctx,
        name: name,
        anchors: anchors,
        drawables: drawables,
      )
    },
  )
}

/// Merges two or more paths by concatenating their elements. Anchors and visual styling, such as `stroke` and `fill`, are not preserved. When an element's path does not start at the same position the previous element's path ended, a straight line is drawn between them so that the final path is continuous. You must then pay attention to the direction in which element paths are drawn.
///
/// ```example
/// merge-path(fill: white, {
///   line((0, 0), (1, 0))
///   bezier((), (0, 0), (1,1), (0,1))
/// })
/// ```
///
/// Elements hidden via [hide](../grouping/hide) are ignored.
///
/// == Styling
/// *Root*: `merge-path`
///
/// == Anchors
/// / centroid: Centroid of the _closed and non self-intersecting_ shape. Only exists if `close` is true.
///   Supports path anchors and shapes where all vertices share the same z-value.
///
/// - body (elements): Elements with paths to be merged together.
/// - join (bool): Connect all sub-paths with a straight line
/// - close (bool): Close the path with a straight line from the start of the path to its end.
/// - ignore-marks (bool): If true, remove marks from input elements
/// - ignore-hidden (bool): If true, ignore all hidden elements
/// - name (none,str):
/// - ..style (style):
#let merge-path(body, join: true, ignore-marks: true, ignore-hidden: true, close: false, name: none, ..style) = {
  // No extra positional arguments from the style sink
  assert.eq(
    style.pos(),
    (),
    message: "Unexpected positional arguments: " + repr(style.pos()),
  )
  let style = style.named()

  return (
    ctx => {
      let ctx = ctx
      let subpaths = ()

      for element in body {
        let r = process.element(ctx, element)
        if r != none {
          ctx = r.ctx

          let tags = (drawable.TAG.debug,)
          if ignore-hidden { tags.push(drawable.TAG.hidden) }
          if ignore-marks { tags.push(drawable.TAG.mark) }

          let drawables = drawable.filter-tagged(r.drawables, ..tags)
          if join and drawables.len() > 0 and subpaths.len() > 0 {
            let (origin, closed, segments) = subpaths.last()
            let (next-origin, _, next-segments) = drawables.first().segments.first()

            // Close the gap using a line
            if next-origin != path-util.subpath-end(subpaths.last()) {
              segments.push(("l", next-origin))
            }

            segments += next-segments
            subpaths.last() = (origin, closed or close, segments)
            subpaths += drawables.slice(1).filter(d => {
              d.type == "path"
            }).map(d => d.segments).join()
          } else {
            subpaths += drawables.filter(d => {
              d.type == "path"
            }).map(d => d.segments).join()
          }
        }
      }

      // Close paths
      if close {
        subpaths = subpaths.map(((origin, closed, elems)) => {
          (origin, close or closed, elems)
        })
      }

      let style = styles.resolve(ctx.style, merge: style, root: "merge-path")
      let drawables = drawable.path(fill: style.fill, fill-rule: style.fill-rule, stroke: style.stroke, subpaths)

      let (transform, anchors) = anchor_.setup(
        name => {
          if name == "centroid" {
            // Try finding a closed shapes center by
            // Sampling it to a polygon.
            return polygon_.simple-centroid(polygon_.from-subpath(drawables.segments.first()))
          }
        },
        if close != none { ("centroid",) } else { () },
        name: name,
        transform: none,
        path-anchors: true,
        path: drawables,
      )

      // Place marks and adjust segments
      if mark_.check-mark(style.mark) {
        drawables = mark_.place-marks-along-path(ctx, style.mark, transform, drawables)
      } else {
        drawables = drawable.apply-transform(transform, drawables)
      }

      return (
        ctx: ctx,
        name: name,
        anchors: anchors,
        drawables: drawables,
      )
    },
  )
}

/// Draws an axis aligned bounding box around all given coordinates and/or elements.
/// Everything else (styling, anchors) is similar to `rect`.
///
/// Bounds of elements are calculated by computing the bounding box of their paths,
/// or as a fallback, using all anchors of the element.
///
/// ```example
/// circle((1, 1), radius: 0.1, fill: blue, name: "c1")
/// circle((0, 1), radius: 0.1, fill: red, name: "c2")
/// rect((0, 2), (1, 2.5), name: "r1")
/// rect-around("c1", "c2", "r1", stroke: yellow, padding: 0.1)
/// ```
/// - ..pts-style (coordinates,style): Positional two or more coordinates/elements to calculate bounding box of. Accepts style key-value pairs.
/// - ignore-marks (bool): If true, ignore mark shapes when calculating a shape's bounding box
/// - ignore-hidden (bool):
/// - ignore-floating (bool):
/// - ignore-shapes (bool): Use only anchors for bounds calculation
///
/// == Styling
/// The padding attribute can be used to control spacing.
/// Other attributes are forwarded to the rect shape.
///
/// == Anchors
/// The same as for the rect shape.
#let rect-around(..pts-style, ignore-marks: false, ignore-hidden: false, ignore-floating: false, ignore-shapes: false) = {
  let pts = pts-style.pos()
  let style = pts-style.named()

  get-ctx(ctx => {

    let inverse = matrix.inverse(ctx.transform)

    let bounds = ()
    for pt in pts {
      // If elements are given (by name)
      if type(pt) == str and pt in ctx.nodes {
        let original = if not ignore-shapes { ctx.nodes.at(pt).at("drawables", default: ()) } else { () }
        let filtered = drawable.filter-tagged(
          original,
          drawable.TAG.debug,
          if ignore-marks { drawable.TAG.mark },
          if ignore-hidden { drawable.TAG.hidden },
          if ignore-floating { drawable.TAG.no-bounds },
        )

        if filtered != () {
          for d in filtered {
            bounds += path-util.bounds(d.segments, transform: inverse)
          }
        } else if original == () {
          // If we have no drawables (e.g. an anchor element)
          // we fall back to all anchors the element has.
          let anchors = (ctx.nodes.at(pt).anchors)(()).map(v => pt + "." + v)
          let (_, ..pts) = coordinate.resolve(ctx, ..anchors)
          bounds += pts
        }
      } else {
        (ctx, pt) = coordinate.resolve(ctx, pt)
        bounds.push(pt)
      }
    }

    if bounds == () {
      return
    }

    let style = styles.resolve(ctx.style, merge: style, root: "rect", base: (padding: none))

    // Resolve padding and convert to canvas units
    let padding = util.as-padding-dict(style.padding)
    // Swap top and bottom padding for reasons
    (padding.top, padding.bottom) = (padding.bottom, padding.top)
    for (k, v) in padding {
      padding.insert(k, util.resolve-number(ctx, v))
    }

    let new-bounds = aabb.padded(aabb.aabb(bounds), padding)
    rect(new-bounds.low, new-bounds.high, ..style)
  })
}

/// Create a new path from a SVG-like list of commands.
///
/// The following commands are supported (uppercase command names use absolute coordinates, lowercase use relative coordinates)
/// - `("l", coordinate)` line to `coordinate`
/// - `("h", number)` Horizontal line
/// - `("v", number)` Vertical line
/// - `("m", coordinate)` Move to `coordinate`
/// - `("c", ctrl-coordinate-a, ctrl-coordinate-b, coordinate)` Cubic bezier curve to `coordinate` with two control points a and b
/// - `("q", ctrl-coordinate, coordinate)` Quadratic bezier curve
/// - `("z",)` Close the current path
/// - `("anchor", "<anchor-name>", [coordinate=(0, 0)])` named anchor.
///   If the anchor coordinate is unset, the default `(0, 0, 0)` is used.
///   The anchor named "default" serves as origin for the `anchor:` argument.
///
/// ```example
/// svg-path(("h", 2),
///          ("anchor", "here"),
///          ("c", (0, 1), (0, 0), (-1, 0)),
///          ("v", -0.5),
///          ("h", -1),
///          ("z",), name: "svg")
/// circle("svg.here", fill: white, radius: 0.1cm)
/// ```
///
/// - name (none, string):
/// - anchor (none, coordinate):
/// - ..commands-style (any): Path commands and style keys
#let svg-path(name: none, anchor: none, ..commands-style) = {
  let style = commands-style.named()
  let commands = commands-style.pos().map(cmd => {
    if type(cmd) == str {
      (cmd,)
    } else {
      cmd
    }
  })

  assert.ne(commands, (),
    message: "Empty svg-path commands")

  return (ctx => {
    let paths = ()

    let origin = (0.0, 0.0, 0.0)
    let current = ()

    // Dictionary of user anchors
    let anchors = (:)

    for ((cmd, ..args)) in commands {
      assert(cmd in ("m", "M", "l", "L", "c", "C", "h", "H", "v", "V", "z", "Z", "q", "Q", "anchor", "Anchor"),
        message: "Unknown svg-path command: " + repr(cmd))

      // Transform lower-case commands to relative coordinates
      let is-relative = cmd in ("m", "l", "c", "h", "v", "q", "anchor")
      let wrap-coordinate = if is-relative {
        x => (rel: x)
      } else {
        x => x
      }

      // The name of the current anchor command
      let current-name = none

      if cmd in ("h", "H") {
        assert.eq(args.len(), 1)
        let (x, ..rest) = args
        args = ((x, 0.0, 0.0),)
        cmd = if cmd == "h" { "l" } else { "L" }
      } else if cmd in ("v", "V") {
        assert.eq(args.len(), 1)
        let (y, ..rest) = args
        args = ((0.0, y, 0.0),)
        cmd = if cmd == "v" { "l" } else { "L" }
      } else if cmd in ("anchor", "Anchor") {
        current-name = args.at(0)
        args = if args.len() != 1 {
          args.slice(1)
        } else {
          ((0, 0, 0),)
        }
      }

      // Save the current coordinate before
      // resolving the list of arguments.
      let prev-pt = ctx.prev.pt

      (ctx, ..args) = coordinate.resolve(ctx, ..args.map(wrap-coordinate))

      if cmd in ("z", "Z") {
        assert.eq(args.len(), 0)
        if current != () {
          paths.push(path-util.make-subpath(origin, current, closed: true))
        }

        current = ()
      }

      if cmd in ("m", "M", "l", "L") {
        if cmd in ("m", "M") {
          assert.eq(args.len(), 1)
          origin = args.at(0, default: (0, 0, 0))
          args.pop()
        }

        current += args.map(pt => ("l", pt))
      } else if cmd in ("c", "C") {
        assert.eq(args.len(), 3)
        let (c1, c2, pt) = args
        current.push(("c", c1, c2, pt))
      } else if cmd in ("q", "Q") {
        assert.eq(args.len(), 2)
        let (c1, pt) = args
        let (_, pt, c1, c2) = bezier_.quadratic-to-cubic(prev-pt, pt, c1)
        current.push(("c", c1, c2, pt))
      } else if cmd in ("anchor", "Anchor") {
        assert.eq(args.len(), 1)
        assert(current-name not in (none, ""))
        anchors.insert(current-name, args.at(0))
      }
    }

    if current != () {
      paths.push(path-util.make-subpath(origin, current, closed: false))
    }

    let style = styles.resolve(ctx.style, merge: style)
    let drawables = drawable.path(paths, stroke: style.stroke, fill: style.fill, fill-rule: style.fill-rule)

    let (transform, anchors) = anchor_.setup(
      key => anchors.at(key),
      anchors.keys(),
      default: if "default" in anchors { "default" } else { none },
      name: name,
      offset-anchor: anchor,
      transform: ctx.transform,
      // For border anchors we would need a radius + a "center" anchor.
      // border-anchors: "center" in anchors,
      path-anchors: true,
      path: drawables,
    )

    if mark_.check-mark(style.mark) {
      drawables = mark_.place-marks-along-path(ctx, style.mark, transform, drawables)
    } else {
      drawables = drawable.apply-transform(transform, drawables)
    }

    return (
      ctx: ctx,
      name: name,
      anchors: anchors,
      drawables: drawables,
    )
  },)
}
