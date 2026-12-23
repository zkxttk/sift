package cn.sift;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;

class RulesTest {
  @Test
  void ratings() {
    int[] first = {1000, 1400, 1600, 1800};
    int[][] delta = {{106, -11, -95}, {56, 41, -96}, {46, 59, -105}, {40, 70, -110}};
    for (int i = 0; i < 4; i++)
      assertArrayEquals(
          delta[i], RatingPolicy.deltas(new int[] {first[i], 1000, 1000}, new double[] {1, 2, 3}));
    assertTrue(RatingPolicy.eligible(true, 1600, 1600));
    assertFalse(RatingPolicy.eligible(true, 1600, 1601));
    assertArrayEquals(
        new int[] {0, 0}, RatingPolicy.deltas(new int[] {1000, 1000}, new double[] {1.5, 1.5}));
    assertArrayEquals(new int[] {0}, RatingPolicy.deltas(new int[] {1000}, new double[] {1}));
  }

  @Test
  void whitespace() {
    assertEquals(0, JudgeGateway.verdict(3, false, "3\r\n", "3"));
    assertEquals(1, JudgeGateway.verdict(3, false, "3 ", "3"));
    assertEquals(1, JudgeGateway.verdict(3, false, "3\n\n", "3\n"));
  }

  @Test
  void verdicts() {
    assertEquals(2, JudgeGateway.verdict(5, false, "", ""));
    assertEquals(3, JudgeGateway.verdict(11, true, "", ""));
    assertEquals(4, JudgeGateway.verdict(11, false, "", ""));
    assertEquals(5, JudgeGateway.verdict(6, false, "", ""));
    assertEquals(8, JudgeGateway.verdict(13, false, "", ""));
  }
}
