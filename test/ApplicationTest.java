import org.junit.*;
import play.test.*;
import play.mvc.*;
import play.mvc.Http.*;
import models.*;

public class ApplicationTest extends FunctionalTest {

    @Test
    public void testThatIndexPageWorks() {
        Response response = GET("/");
        assertIsOk(response);
        assertContentType("text/html", response);
        assertCharset(play.Play.defaultWebEncoding, response);
    }

    @Test
    public void footerIsWellFormedAndSizedToTheContainer() {
        // The footer credit was closed with a mismatched </h1>.
        String index = getContent(GET("/"));
        assertTrue("footer h5 should be closed with </h5>",
                index.contains("made by Bruno and Guilherme</h5>"));
        assertFalse("footer h5 must not be closed with </h1>",
                index.contains("made by Bruno and Guilherme</h1>"));

        // The fixed footer bar must match the Bootstrap .container width
        // (750/970/1170px at the breakpoints), not a viewport fraction
        // that only lines up at one window size.
        Response css = GET("/public/css/main.css");
        assertIsOk(css);
        // Static files are streamed, so the functional-test harness does
        // not capture the body; assert on the shipped file instead.
        String mainCss = play.libs.IO.readContentAsString(
                play.Play.getFile("public/css/main.css")).replaceAll("\\s+", "");
        assertFalse("footer width must not be a vw fraction",
                mainCss.contains("61vw"));
        assertTrue(mainCss.contains("width:750px"));
        assertTrue(mainCss.contains("width:970px"));
        assertTrue(mainCss.contains("width:1170px"));
    }
    
}