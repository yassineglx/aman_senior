package ma.emsi.amansenior.shared;

import org.springframework.http.HttpStatus;

import java.util.Map;

public class DomainException extends RuntimeException {
    private final HttpStatus status;
    private final String errorCode;
    private final Map<String, Object> properties;

    public DomainException(HttpStatus status, String errorCode, String message) {
        this(status, errorCode, message, Map.of());
    }

    public DomainException(HttpStatus status, String errorCode, String message, Map<String, Object> properties) {
        super(message);
        this.status = status;
        this.errorCode = errorCode;
        this.properties = properties == null ? Map.of() : Map.copyOf(properties);
    }

    public HttpStatus getStatus() {
        return status;
    }

    public String getErrorCode() {
        return errorCode;
    }

    public Map<String, Object> getProperties() {
        return properties;
    }
}
