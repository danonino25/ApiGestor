package com.mx.cbtis.gestor.config;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;

import javax.servlet.FilterChain;
import javax.servlet.ServletException;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Protege /actuator/prometheus con un token "Bearer".
 * - /actuator/health e /info siguen publicos (los usan Render y el monitoreo).
 * - El token llega por la variable de entorno METRICS_TOKEN (Terraform lo genera);
 *   si no esta definida (entorno local) las metricas quedan abiertas.
 */
@Component
public class MetricsTokenFilter extends OncePerRequestFilter {

	private static final String RUTA_METRICAS = "/actuator/prometheus";

	private final String token;

	public MetricsTokenFilter(@Value("${METRICS_TOKEN:}") String token) {
		this.token = token == null ? "" : token.trim();
	}

	@Override
	protected boolean shouldNotFilter(HttpServletRequest request) {
		return token.isEmpty() || !request.getRequestURI().startsWith(RUTA_METRICAS);
	}

	@Override
	protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
			throws ServletException, IOException {
		String esperado = "Bearer " + token;
		String recibido = request.getHeader("Authorization");
		if (recibido != null && MessageDigest.isEqual(
				esperado.getBytes(StandardCharsets.UTF_8), recibido.getBytes(StandardCharsets.UTF_8))) {
			chain.doFilter(request, response);
		} else {
			response.setHeader("WWW-Authenticate", "Bearer");
			response.sendError(HttpServletResponse.SC_UNAUTHORIZED);
		}
	}
}
