/// Index of the stop in [values] closest to [value].
int nearestPreset(List<double> values, double value) {
  var best = 0;
  for (var i = 1; i < values.length; i++) {
    if ((values[i] - value).abs() < (values[best] - value).abs()) best = i;
  }
  return best;
}
