import org.junit.*;
import play.test.*;
import play.mvc.Http.*;
import models.*;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Functional tests for the Usuarios/Cargos CRUD endpoints, exercising the
 * same routes and query-string parameters the AngularJS frontend sends
 * (public/js/services/usuarioService.js and cargoService.js).
 */
public class CrudTest extends FunctionalTest {

    @Before
    public void setUp() {
        Fixtures.deleteAllModels();
    }

    private static String idFromJson(String json) {
        // A Usuario JSON nests its Cargo (with its own id) before the
        // top-level id, so take the last id in the document.
        Matcher matcher = Pattern.compile("\"id\"\\s*:\\s*(\\d+)").matcher(json);
        String id = null;
        while (matcher.find()) {
            id = matcher.group(1);
        }
        assertNotNull("expected an id in JSON: " + json, id);
        return id;
    }

    @Test
    public void cargoCreateListGetAndEdit() {
        Response created = POST("/cargos?cargo=Analista");
        assertIsOk(created);
        String id = idFromJson(getContent(created));
        assertContentMatch("Analista", created);

        // Saving the same nome again returns the existing cargo.
        Response duplicate = POST("/cargos?cargo=Analista");
        assertIsOk(duplicate);
        assertEquals(id, idFromJson(getContent(duplicate)));
        assertEquals(1, Cargo.count());

        Response list = GET("/cargos");
        assertIsOk(list);
        assertContentMatch("Analista", list);

        Response found = GET("/cargos/" + id);
        assertIsOk(found);
        assertContentMatch("Analista", found);

        Response edited = PUT("/cargos/edit/" + id + "?cargo=Gerente",
                "application/x-www-form-urlencoded", "");
        assertIsOk(edited);
        assertContentMatch("Gerente", GET("/cargos/" + id));
    }

    @Test
    public void usuarioCreateListGetEditAndDelete() {
        Response created = POST("/usuarios?nome=Maria+Silva&cpf=11111111111"
                + "&dataNascimento=1990-01-15&sexo=F&cargo=Analista");
        assertIsOk(created);
        String id = idFromJson(getContent(created));
        assertContentMatch("Maria Silva", created);
        // The cargo named on the usuario is created on demand.
        assertNotNull(Cargo.find("byNome", "Analista").first());

        Response list = GET("/usuarios");
        assertIsOk(list);
        assertContentMatch("11111111111", list);

        Response found = GET("/usuarios/" + id);
        assertIsOk(found);
        assertTrue("GET /usuarios/" + id + " returned: " + getContent(found),
                getContent(found).contains("Maria Silva"));

        Response edited = PUT("/usuarios/edit/" + id
                + "?nome=Maria+Souza&cpf=11111111111&dataNascimento=1990-01-15&cargo=Gerente",
                "application/x-www-form-urlencoded", "");
        assertIsOk(edited);
        Response afterEdit = GET("/usuarios/" + id);
        assertContentMatch("Maria Souza", afterEdit);
        assertContentMatch("Gerente", afterEdit);

        Response deleted = PUT("/usuarios/delete?cpf=11111111111",
                "application/x-www-form-urlencoded", "");
        assertIsOk(deleted);
        Usuario usuario = Usuario.findById(Long.valueOf(id));
        assertTrue("delete is a soft delete (removido=true)", usuario.removido);
    }

    @Test
    public void usuarioWithDuplicateCpfIsRejected() {
        assertIsOk(POST("/usuarios?nome=Ana&cpf=22222222222"
                + "&dataNascimento=1985-05-20&sexo=F&cargo=Analista"));

        Response duplicate = POST("/usuarios?nome=Outra+Ana&cpf=22222222222"
                + "&dataNascimento=1985-05-20&sexo=F&cargo=Analista");
        assertStatus(500, duplicate);
        assertContentMatch("cpf", duplicate);
        assertEquals(1, Usuario.count());
    }
}
