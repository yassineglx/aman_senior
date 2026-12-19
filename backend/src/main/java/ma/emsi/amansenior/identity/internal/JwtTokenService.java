package ma.emsi.amansenior.identity.internal;

import com.fasterxml.jackson.databind.ObjectMapper;
import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.Role;
import ma.emsi.amansenior.shared.TimeProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Service
class JwtTokenService {

    static final Duration ACCESS_TTL = Duration.ofMinutes(15);
    static final Duration REFRESH_TTL = Duration.ofDays(30);

    private static final Base64.Encoder B64 = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder B64_DEC = Base64.getUrlDecoder();

    private final byte[] signingKey;
    private final ObjectMapper objectMapper;
    private final TimeProvider timeProvider;

    JwtTokenService(
            @Value("${app.security.jwt-secret:DEV_ONLY_JWT_HMAC_SECRET_KEY_MINIMUM_32_BYTES_LONG}") String secret,
            ObjectMapper objectMapper,
            TimeProvider timeProvider
    ) {
        this.signingKey = secret.getBytes(StandardCharsets.UTF_8);
        this.objectMapper = objectMapper;
        this.timeProvider = timeProvider;
    }

    record ParsedClaims(UUID userId, Role role, long tokenVersion, Instant expiresAt) {
    }

    String createAccessToken(UserEntity user) {
        try {
            Instant now = timeProvider.now();
            Instant exp = now.plus(ACCESS_TTL);
            String header = B64.encodeToString(
                    objectMapper.writeValueAsBytes(Map.of("alg", "HS256", "typ", "JWT"))
            );
            String payload = B64.encodeToString(
                    objectMapper.writeValueAsBytes(Map.of(
                            "sub", user.getId().toString(),
                            "role", user.getRole().name(),
                            "ver", user.getTokenVersion(),
                            "iat", now.getEpochSecond(),
                            "exp", exp.getEpochSecond()
                    ))
            );
            String signingInput = header + "." + payload;
            return signingInput + "." + sign(signingInput);
        } catch (Exception e) {
            throw new IllegalStateException("Unable to mint JWT", e);
        }
    }

    Optional<ParsedClaims> parseAndVerify(String token) {
        try {
            String[] parts = token.split("\\.");
            if (parts.length != 3) {
                return Optional.empty();
            }
            String expectedSig = sign(parts[0] + "." + parts[1]);
            if (!MessageDigest.isEqual(
                    expectedSig.getBytes(StandardCharsets.UTF_8),
                    parts[2].getBytes(StandardCharsets.UTF_8)
            )) {
                return Optional.empty();
            }
            Map<?, ?> claims = objectMapper.readValue(B64_DEC.decode(parts[1]), Map.class);
            long expEpoch = ((Number) claims.get("exp")).longValue();
            Instant exp = Instant.ofEpochSecond(expEpoch);
            if (!exp.isAfter(timeProvider.now())) {
                return Optional.empty();
            }
            UUID userId = UUID.fromString((String) claims.get("sub"));
            Role role = Role.valueOf((String) claims.get("role"));
            long ver = ((Number) claims.get("ver")).longValue();
            return Optional.of(new ParsedClaims(userId, role, ver, exp));
        } catch (Exception e) {
            return Optional.empty();
        }
    }

    AuthenticatedPrincipal toPrincipal(ParsedClaims claims) {
        return new AuthenticatedPrincipal(claims.userId(), claims.role(), "default");
    }

    private String sign(String data) throws Exception {
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(signingKey, "HmacSHA256"));
        return B64.encodeToString(mac.doFinal(data.getBytes(StandardCharsets.UTF_8)));
    }
}
