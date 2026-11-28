package com.example.backend.util;

import com.example.backend.entity.LicenseExpiryStatus;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;

@Component
public class ExpiryStatusCalculator {

    private final ZoneId zoneId;
    private final int warningDays;
    private final Clock clock;

    @Autowired
    public ExpiryStatusCalculator(
            @Value("${app.timezone:${APP_TIMEZONE:Asia/Dhaka}}") String timezone,
            @Value("${app.document-expiry-warning-days:${DOCUMENT_EXPIRY_WARNING_DAYS:30}}") int warningDays,
            Clock clock
    ) {
        ZoneId parsedZone;
        try {
            parsedZone = ZoneId.of(timezone);
        } catch (Exception e) {
            parsedZone = ZoneId.of("Asia/Dhaka");
        }
        this.zoneId = parsedZone;
        this.warningDays = warningDays > 0 ? warningDays : 30;
        this.clock = clock != null ? clock : Clock.systemDefaultZone();
    }

    public ExpiryStatusCalculator(String timezone, int warningDays) {
        this(timezone, warningDays, Clock.systemDefaultZone());
    }

    public LocalDate getToday() {
        return LocalDate.now(clock.withZone(zoneId));
    }

    public LocalDate getWarningThreshold() {
        return getToday().plusDays(warningDays);
    }

    public LocalDate getStartOfMonth() {
        LocalDate today = getToday();
        return today.withDayOfMonth(1);
    }

    public LocalDate getEndOfMonth() {
        LocalDate today = getToday();
        return today.withDayOfMonth(today.lengthOfMonth());
    }

    public LocalDate getStartOfMonthsAgo(int months) {
        LocalDate today = getToday();
        return today.minusMonths(months).withDayOfMonth(1);
    }

    public LicenseExpiryStatus calculateStatus(LocalDate expiryDate) {
        if (expiryDate == null) {
            return LicenseExpiryStatus.NO_EXPIRY;
        }

        LocalDate today = getToday();
        if (expiryDate.isBefore(today)) {
            return LicenseExpiryStatus.EXPIRED;
        }

        LocalDate warningThreshold = getWarningThreshold();
        if (!expiryDate.isAfter(warningThreshold)) {
            return LicenseExpiryStatus.EXPIRING_SOON;
        }

        return LicenseExpiryStatus.VALID;
    }

    public boolean isExpired(LocalDate expiryDate) {
        return calculateStatus(expiryDate) == LicenseExpiryStatus.EXPIRED;
    }

    public boolean isExpiringSoon(LocalDate expiryDate) {
        return calculateStatus(expiryDate) == LicenseExpiryStatus.EXPIRING_SOON;
    }

    public ZoneId getZoneId() {
        return zoneId;
    }

    public int getWarningDays() {
        return warningDays;
    }

    public Clock getClock() {
        return clock;
    }
}
