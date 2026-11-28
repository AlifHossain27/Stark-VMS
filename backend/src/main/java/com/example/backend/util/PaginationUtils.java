package com.example.backend.util;

import com.example.backend.exception.BadRequestException;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;

import java.util.Map;
import java.util.Set;

public class PaginationUtils {

    private PaginationUtils() {
    }

    public static Pageable createPageable(
            Integer page,
            Integer size,
            String sortParam,
            Set<String> allowedSortFields,
            Sort defaultSort
    ) {
        return createPageable(page, size, sortParam, allowedSortFields, defaultSort, Set.of(), null);
    }

    public static Pageable createPageable(
            Integer page,
            Integer size,
            String sortParam,
            Set<String> allowedSortFields,
            Sort defaultSort,
            Set<String> caseInsensitiveFields,
            String tieBreakerField
    ) {
        int pageNumber = page != null ? page : 0;
        int pageSize = size != null ? size : 10;

        if (pageNumber < 0) {
            throw new BadRequestException(
                    "INVALID_PAGE_PARAMS",
                    "Page index must not be less than zero",
                    Map.of("page", "must be >= 0")
            );
        }

        if (pageSize < 1 || pageSize > 100) {
            throw new BadRequestException(
                    "INVALID_PAGE_PARAMS",
                    "Page size must be between 1 and 100",
                    Map.of("size", "must be between 1 and 100")
            );
        }

        Sort sort = defaultSort;
        if (sortParam != null && !sortParam.isBlank()) {
            String[] parts = sortParam.split(",");
            String field = parts[0].trim();

            if (!allowedSortFields.contains(field)) {
                throw new BadRequestException(
                        "INVALID_SORT",
                        "Sort field '" + field + "' is not supported. Allowed sort fields: " + allowedSortFields,
                        Map.of("sort", "unsupported sort field: " + field)
                );
            }

            Sort.Direction direction = Sort.Direction.ASC;
            if (parts.length > 1) {
                String dirString = parts[1].trim().toLowerCase();
                if ("desc".equals(dirString)) {
                    direction = Sort.Direction.DESC;
                } else if ("asc".equals(dirString)) {
                    direction = Sort.Direction.ASC;
                } else {
                    throw new BadRequestException(
                            "INVALID_SORT",
                            "Invalid sort direction '" + parts[1] + "'. Must be 'asc' or 'desc'",
                            Map.of("sort", "invalid sort direction")
                    );
                }
            }

            Sort.Order primaryOrder;
            if ("submittedAt".equals(field)) {
                primaryOrder = new Sort.Order(direction, "submittedAt").nullsLast();
            } else if (caseInsensitiveFields != null && caseInsensitiveFields.contains(field)) {
                primaryOrder = new Sort.Order(direction, field).ignoreCase();
            } else {
                primaryOrder = new Sort.Order(direction, field);
            }

            sort = Sort.by(primaryOrder);

            if (tieBreakerField != null && !tieBreakerField.equals(field)) {
                sort = sort.and(Sort.by(direction, tieBreakerField));
            }
        } else if (tieBreakerField != null && defaultSort != null) {
            if (defaultSort.getOrderFor(tieBreakerField) == null) {
                Sort.Order firstOrder = defaultSort.iterator().hasNext() ? defaultSort.iterator().next() : null;
                Sort.Direction tieDirection = firstOrder != null ? firstOrder.getDirection() : Sort.Direction.DESC;
                sort = defaultSort.and(Sort.by(tieDirection, tieBreakerField));
            }
        }

        return PageRequest.of(pageNumber, pageSize, sort);
    }
}
