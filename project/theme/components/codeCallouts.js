const targets = new Map()

export function registerCodeCalloutTarget(id, reveal) {
  targets.set(id, reveal)
  return () => {
    if (targets.get(id) === reveal)
      targets.delete(id)
  }
}

export function revealCodeCallout(id, line, rows) {
  targets.get(id)?.(line, rows)
}
