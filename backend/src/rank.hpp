#pragma once
// Search result ranking: order merged results from all sources by how well the title
// matches the query, instead of source order. Titles are compared in a Latin
// skeleton (Cyrillic transliterated, c/k folded, punctuation dropped) so a Latin query
// like "Homunculus" lines up with the Russian title "Гомункул", while spin-offs
// ("Eye of Homunculus", "Глаз Гомункула") score low because of their extra words.

#include "json.hpp"

#include <algorithm>
#include <cstdint>
#include <string>
#include <vector>

namespace rank {

inline std::vector<uint32_t> decodeUtf8(const std::string& s) {
    std::vector<uint32_t> out;
    for (size_t i = 0; i < s.size();) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        uint32_t cp = c;
        int n = 1;
        if (c >= 0xF0 && i + 3 < s.size() + 0) { cp = c & 0x07; n = 4; }
        else if (c >= 0xE0) { cp = c & 0x0F; n = 3; }
        else if (c >= 0xC0) { cp = c & 0x1F; n = 2; }
        for (int k = 1; k < n && i + k < s.size(); ++k) cp = (cp << 6) | (static_cast<unsigned char>(s[i + k]) & 0x3F);
        out.push_back(cp);
        i += n;
    }
    return out;
}

inline const char* translitCyr(uint32_t cp) {
    static const char* tbl[] = {"a", "b", "v", "g", "d", "e", "zh", "z", "i", "i", "k", "l", "m", "n", "o", "p",
                                "r", "s", "t", "u", "f", "h", "c", "ch", "sh", "sh", "", "y", "", "e", "yu", "ya"};
    if (cp >= 0x410 && cp <= 0x42F) return tbl[cp - 0x410];
    if (cp >= 0x430 && cp <= 0x44F) return tbl[cp - 0x430];
    if (cp == 0x451 || cp == 0x401) return "e";
    return nullptr;
}

// Latin skeleton: lowercase ascii letters/digits, words separated by one space.
inline std::string skeleton(const std::string& in) {
    std::string out;
    bool sep = false;
    auto push = [&](char c) {
        if (c == ' ') { sep = true; return; }
        if (sep && !out.empty()) out.push_back(' ');
        sep = false;
        if (c == 'k') c = 'c';  // gomunkul ~ homunculus
        out.push_back(c);
    };
    for (uint32_t cp : decodeUtf8(in)) {
        if (cp < 128) {
            char c = static_cast<char>(cp);
            if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
            if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9')) push(c); else push(' ');
        } else if (const char* t = translitCyr(cp)) {
            for (const char* p = t; *p; ++p) push(*p);
        } else {
            push(' ');
        }
    }
    return out;
}

inline double similarity(const std::string& a, const std::string& b) {
    if (a.empty() || b.empty()) return 0.0;
    if (a == b) return 1.0;
    std::vector<int> prev(b.size() + 1), cur(b.size() + 1);
    for (size_t j = 0; j <= b.size(); ++j) prev[j] = static_cast<int>(j);
    for (size_t i = 1; i <= a.size(); ++i) {
        cur[0] = static_cast<int>(i);
        for (size_t j = 1; j <= b.size(); ++j) {
            int sub = prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
            cur[j] = std::min({prev[j] + 1, cur[j - 1] + 1, sub});
        }
        std::swap(prev, cur);
    }
    double d = prev[b.size()];
    return std::max(0.0, 1.0 - d / static_cast<double>(std::max(a.size(), b.size())));
}

inline std::string stripParens(const std::string& t) {
    std::string out;
    int depth = 0;
    for (char c : t) {
        if (c == '(' || c == '[') ++depth;
        else if ((c == ')' || c == ']') && depth > 0) --depth;
        else if (depth == 0) out.push_back(c);
    }
    return out;
}

inline double score(const std::string& query, const std::string& title) {
    std::string q = skeleton(query);
    double best = similarity(q, skeleton(title));
    std::string bare = skeleton(stripParens(title));
    if (!bare.empty() && bare != skeleton(title)) best = std::max(best, 0.97 * similarity(q, bare));
    // Whole-word prefix of a longer title ("Homunculus" -> "Homunculus Serpent"): mild credit.
    std::string t = skeleton(title);
    if (!q.empty() && t.size() > q.size() && t.compare(0, q.size(), q) == 0 && t[q.size()] == ' ')
        best = std::max(best, 0.6 + 0.3 * static_cast<double>(q.size()) / static_cast<double>(t.size()));
    return best;
}

// Stable sort of the result array, best match first.
inline void sortResults(Json::Value& results, const std::string& query) {
    if (!results.isArray() || results.size() < 2 || skeleton(query).empty()) return;
    auto& arr = results.asArrayMut();
    std::vector<std::pair<double, Json::Value>> scored;
    scored.reserve(arr.size());
    for (auto& it : arr) scored.emplace_back(score(query, it["title"].str()), it);
    std::stable_sort(scored.begin(), scored.end(), [](const auto& x, const auto& y) { return x.first > y.first; });
    for (size_t i = 0; i < arr.size(); ++i) arr[i] = std::move(scored[i].second);
}

}  // namespace rank
