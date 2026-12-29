use laravel::auth::Authenticate;
use laravel::prelude::*;

use crate::http::guards::ApiTokens;
use crate::http::handlers::{bookings, venues};

pub fn routes(route: &mut Router) {
    route.get("/venues/{venue}", venues::show);
    route.get("/venues/{venue}/slots", venues::slots);

    route.middleware(Authenticate::via::<ApiTokens>()).group(|route| {
        route.get("/me/bookings", bookings::index);
        route.post("/bookings", bookings::store);
    });
}
