import com.dgtlchika.rootdiag.Widevine;

/**
 * Widevine ヘルパーの JVM 単体テスト。
 * MediaDrm 本体は Android 専用なので、ここでは Android 非依存の
 * 解釈ロジック（レベル文字列の正規化と表示文）だけを検証する。
 *
 * 使い方:
 *   javac -d out ../../app/src/com/dgtlchika/rootdiag/Widevine.java WidevineTest.java
 *   java -cp out WidevineTest
 */
public class WidevineTest {

    private static int pass = 0;
    private static int fail = 0;

    private static void eq(String name, Object got, Object want) {
        if (String.valueOf(got).equals(String.valueOf(want))) {
            pass++;
            System.out.println("PASS: " + name);
        } else {
            fail++;
            System.out.println("FAIL: " + name + " got=" + got + " want=" + want);
        }
    }

    private static void contains(String name, String got, String want) {
        if (got != null && got.contains(want)) {
            pass++;
            System.out.println("PASS: " + name);
        } else {
            fail++;
            System.out.println("FAIL: " + name + " got=" + got + " want-contains=" + want);
        }
    }

    public static void main(String[] args) {
        eq("security level property name", Widevine.PROPERTY_SECURITY_LEVEL, "securityLevel");
        eq("scheme uuid", Widevine.SCHEME_UUID.toString(),
                "edef8ba9-79d6-4ace-a3c8-27dcd51d21ed");
        contains("L1 describe", Widevine.describe("L1"), "L1");
        contains("L1 describe mentions hardware", Widevine.describe("L1"), "ハードウェア保護領域");
        contains("L3 describe", Widevine.describe("L3"), "L3");
        contains("L3 describe mentions software", Widevine.describe("L3"), "ソフトウェア処理のみ");
        contains("L1 with surrounding spaces", Widevine.describe(" L1 "), "L1");
        eq("empty level stays empty", Widevine.describe(""), "");
        eq("null level stays empty", Widevine.describe(null), "");
        eq("blank level stays empty", Widevine.describe("   "), "");
        contains("unknown value is honest", Widevine.describe("L2"), "不明な値");
        contains("lowercase is not silently upgraded", Widevine.describe("l1"), "不明な値");
        eq("normalize null", Widevine.normalize(null), "");
        eq("normalize trims", Widevine.normalize(" L3 "), "L3");

        System.out.println(pass + " passed, " + fail + " failed");
        if (fail > 0) {
            System.exit(1);
        }
    }
}
