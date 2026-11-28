package com.example.backend.specification;

import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleDocument;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import org.springframework.data.jpa.domain.Specification;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

public class VehicleSpecifications {

    private VehicleSpecifications() {
    }

    public static String escapeLike(String input) {
        if (input == null) {
            return "";
        }
        return input
                .replace("\\", "\\\\")
                .replace("%", "\\%")
                .replace("_", "\\_");
    }

    public static Specification<Vehicle> build(
            String q,
            VehicleStatus status,
            VehicleType vehicleType,
            String company,
            Boolean driverAssigned,
            LicenseExpiryStatus documentAlert,
            LocalDate today,
            LocalDate warningThreshold
    ) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();

            if (q != null && !q.trim().isEmpty()) {
                String escaped = escapeLike(q.trim()).toLowerCase();
                String pattern = "%" + escaped + "%";

                Predicate vehicleNumberMatch = cb.like(cb.lower(root.get("vehicleNumber")), pattern, '\\');
                Predicate brandMatch = cb.like(cb.lower(root.get("brand")), pattern, '\\');
                Predicate modelMatch = cb.like(cb.lower(root.get("model")), pattern, '\\');
                Predicate companyMatch = cb.like(cb.lower(root.get("company")), pattern, '\\');

                predicates.add(cb.or(vehicleNumberMatch, brandMatch, modelMatch, companyMatch));
            }

            if (status != null) {
                predicates.add(cb.equal(root.get("status"), status));
            }

            if (vehicleType != null) {
                predicates.add(cb.equal(root.get("vehicleType"), vehicleType));
            }

            if (company != null && !company.trim().isEmpty()) {
                predicates.add(cb.equal(cb.lower(root.get("company")), company.trim().toLowerCase()));
            }

            if (driverAssigned != null) {
                if (driverAssigned) {
                    predicates.add(cb.isNotNull(root.get("driver")));
                } else {
                    predicates.add(cb.isNull(root.get("driver")));
                }
            }

            if (documentAlert != null && (documentAlert == LicenseExpiryStatus.EXPIRED || documentAlert == LicenseExpiryStatus.EXPIRING_SOON)) {
                Subquery<Integer> subquery = query.subquery(Integer.class);
                Root<VehicleDocument> docRoot = subquery.from(VehicleDocument.class);
                subquery.select(cb.literal(1));

                Predicate vehiclePredicate = cb.equal(docRoot.get("vehicle"), root);
                Predicate expiryPredicate;

                if (documentAlert == LicenseExpiryStatus.EXPIRED) {
                    expiryPredicate = cb.and(
                            cb.isNotNull(docRoot.get("expiryDate")),
                            cb.lessThan(docRoot.get("expiryDate"), today)
                    );
                } else {
                    expiryPredicate = cb.and(
                            cb.isNotNull(docRoot.get("expiryDate")),
                            cb.greaterThanOrEqualTo(docRoot.get("expiryDate"), today),
                            cb.lessThanOrEqualTo(docRoot.get("expiryDate"), warningThreshold)
                    );
                }

                subquery.where(vehiclePredicate, expiryPredicate);
                predicates.add(cb.exists(subquery));
            }

            return cb.and(predicates.toArray(new Predicate[0]));
        };
    }
}
