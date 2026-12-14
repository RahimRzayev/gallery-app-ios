import Foundation

/// Sample API payloads. The photo JSON is a trimmed copy of a real `GET /photos` response,
/// so the tests check parsing against the true shape of the API rather than an imagined one.
enum PhotoFixtures {
    /// The answer of `GET /search/photos`: the same photos inside an object, next to the totals.
    /// The shape was read off a real answer on 2026-12-14.
    static let searchResultsJSON =
        Data(#"{ "total": 10005, "total_pages": 5003, "results": "#.utf8) + twoPhotosJSON + Data("}".utf8)

    /// The real answer to a search that matches nothing.
    static let noSearchResultsJSON = Data(#"{ "total": 0, "total_pages": 0, "results": [] }"#.utf8)

    static let twoPhotosJSON = Data(
        #"""
        [
          {
            "id": "kbv8gQgGHqU",
            "slug": "truck-driving-on-a-country-road-kbv8gQgGHqU",
            "created_at": "2026-10-07T17:44:07Z",
            "width": 8192,
            "height": 5464,
            "color": "#d9d9d9",
            "blur_hash": "L+I}#1t7M|Rk_Nj[Rjayo#WBWBs:",
            "description": "Truck driving on a country road. Texas, USA.",
            "alt_description": "Truck driving on a country road",
            "urls": {
              "raw": "https://images.unsplash.com/photo-1791395026796-6f2306503e0e",
              "full": "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?q=85",
              "regular": "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?w=1080",
              "small": "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?w=400",
              "thumb": "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?w=200"
            },
            "likes": 2,
            "liked_by_user": false,
            "user": {
              "id": "Zvj5MXkpgn8",
              "username": "portraitsofmoderndairy",
              "name": "Portraits of Modern Dairy"
            }
          },
          {
            "id": "LSv6FYVaHTg",
            "slug": "woman-in-sunglasses-and-fur-coat-LSv6FYVaHTg",
            "created_at": "2026-03-26T16:57:46Z",
            "width": 2624,
            "height": 3936,
            "color": "#40260c",
            "blur_hash": "LDBLeio$0{9ss.WBI:$j0{NF-W-W",
            "description": null,
            "alt_description": "Woman in sunglasses and fur coat",
            "urls": {
              "raw": "https://images.unsplash.com/photo-1774542646323-f4246d204ffd",
              "full": "https://images.unsplash.com/photo-1774542646323-f4246d204ffd?q=85",
              "regular": "https://images.unsplash.com/photo-1774542646323-f4246d204ffd?w=1080",
              "small": "https://images.unsplash.com/photo-1774542646323-f4246d204ffd?w=400",
              "thumb": "https://images.unsplash.com/photo-1774542646323-f4246d204ffd?w=200"
            },
            "likes": 5,
            "liked_by_user": false,
            "user": {
              "id": "S1fLhrdLTzM",
              "username": "slie_design",
              "name": "Laszlo Barta"
            }
          }
        ]
        """#.utf8
    )

    /// One photo whose caption is empty and whose description is only whitespace.
    static let photoWithBlankTextJSON = Data(
        #"""
        [
          {
            "id": "blank-text",
            "width": 100,
            "height": 100,
            "color": "#000000",
            "description": "   ",
            "alt_description": "",
            "urls": {
              "full": "https://images.unsplash.com/photo-1?q=85",
              "regular": "https://images.unsplash.com/photo-1?w=1080",
              "small": "https://images.unsplash.com/photo-1?w=400",
              "thumb": "https://images.unsplash.com/photo-1?w=200"
            },
            "likes": 0,
            "user": {
              "username": "someone",
              "name": "Some One"
            }
          }
        ]
        """#.utf8
    )
}
