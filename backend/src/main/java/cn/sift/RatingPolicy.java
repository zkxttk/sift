package cn.sift;

/** JDK 21, pure reference calculation. Inputs have already passed eligibility checks. */
public class RatingPolicy {
  static boolean eligible(boolean rated, Integer limit, int before) {
    if (limit != null && limit != 1600) throw new IllegalArgumentException("limit");
    return rated && (limit == null || before <= limit);
  }

  static double seed(int[] ratings, int i, double x) {
    double value = 1;
    for (int j = 0; j < ratings.length; j++)
      if (j != i) value += 1 / (1 + StrictMath.pow(10, (x - ratings[j]) / 400.0));
    return value;
  }

  public static int[] deltas(int[] ratings, double[] ranks) {
    int n = ratings.length;
    if (n != ranks.length) throw new IllegalArgumentException("size");
    int[] result = new int[n];
    if (n < 2) return result;
    long sum = 0;
    for (int i = 0; i < n; i++) {
      double target = StrictMath.sqrt(ranks[i] * seed(ratings, i, ratings[i]));
      double low = 0, high = 8000;
      for (int step = 0; step < 55; step++) {
        double mid = (low + high) / 2;
        if (seed(ratings, i, mid) > target) low = mid;
        else high = mid;
      }
      result[i] = (int) Math.round(((low + high) / 2 - ratings[i]) / 2);
      sum += result[i];
    }
    int correction = (int) Math.round((double) sum / n);
    for (int i = 0; i < n; i++) result[i] -= correction;
    return result;
  }
}
