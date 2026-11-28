// A function with two branches, so coverage can be partial.
export function minutesLabel(minutes: number): string {
  if (minutes >= 60) {
    return `${Math.floor(minutes / 60)} h ${minutes % 60} min`;
  }
  return `${minutes} min`;
}
