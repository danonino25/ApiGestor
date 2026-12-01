package com.mx.cbtis.gestor.config;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

class MetricsTokenFilterTest {

	private MockFilterChain ejecutar(MetricsTokenFilter filtro, String uri, String authorization,
			MockHttpServletResponse resp) throws Exception {
		MockHttpServletRequest req = new MockHttpServletRequest("GET", uri);
		if (authorization != null) {
			req.addHeader("Authorization", authorization);
		}
		MockFilterChain chain = new MockFilterChain();
		filtro.doFilter(req, resp, chain);
		return chain;
	}

	@Test
	void sinTokenConfiguradoLasMetricasQuedanAbiertas() throws Exception {
		MockHttpServletResponse resp = new MockHttpServletResponse();
		MockFilterChain chain = ejecutar(new MetricsTokenFilter(""), "/actuator/prometheus", null, resp);
		assertNotNull(chain.getRequest());
		assertEquals(200, resp.getStatus());
	}

	@Test
	void conTokenCorrectoSePermite() throws Exception {
		MockHttpServletResponse resp = new MockHttpServletResponse();
		MockFilterChain chain = ejecutar(new MetricsTokenFilter("abc"), "/actuator/prometheus", "Bearer abc", resp);
		assertNotNull(chain.getRequest());
	}

	@Test
	void sinTokenOTokenIncorrectoResponde401() throws Exception {
		MockHttpServletResponse resp = new MockHttpServletResponse();
		MockFilterChain chain = ejecutar(new MetricsTokenFilter("abc"), "/actuator/prometheus", "Bearer xyz", resp);
		assertNull(chain.getRequest());
		assertEquals(401, resp.getStatus());

		MockHttpServletResponse resp2 = new MockHttpServletResponse();
		ejecutar(new MetricsTokenFilter("abc"), "/actuator/prometheus", null, resp2);
		assertEquals(401, resp2.getStatus());
	}

	@Test
	void healthYEndpointsDeNegocioNoSeFiltran() throws Exception {
		MockHttpServletResponse resp = new MockHttpServletResponse();
		MockFilterChain chain = ejecutar(new MetricsTokenFilter("abc"), "/actuator/health", null, resp);
		assertNotNull(chain.getRequest());
		MockFilterChain chain2 = ejecutar(new MetricsTokenFilter(null), "/buscarProyectos", null,
				new MockHttpServletResponse());
		assertNotNull(chain2.getRequest());
	}
}
