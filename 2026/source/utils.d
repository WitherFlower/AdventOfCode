module utils;

import core.stdc.stdio;

import numem;
import numem.heap;


version (Malloc_Arena) {
} else {

extern (C) @nogc {
    size_t getPageSize();
    void* reserveMemory(size_t sizeToReserve);
    void freeMemory(void* reservedMemoryBase, size_t reservedSize);
    bool commitMemory(void* commitStartAddress, size_t sizeToCommit);
}

}
enum SIXTY_FOUR_K   = 64 * (1LU << 10);
enum FOUR_GIGABYTES =  4 * (1LU << 30);

version (Malloc_Arena) {

struct MemoryArenaPage {
    @nogc:

    void[] memory;
    size_t usedSize;

    size_t availableSize() => this.memory.length - this.usedSize;
}

struct ArenaAllocator {
    @nogc:

    import core.stdc.stdlib;

    Array!MemoryArenaPage pages;

    MemoryArenaPage* pageWithBiggestAvailableChunk() {
        MemoryArenaPage* resultPage = null;
        size_t resultSize = 0;
        foreach(ref page; pages.asSlice) {
            size_t chunkSize = page.memory.length - page.usedSize;
            if (chunkSize > resultSize) {
                resultSize = chunkSize;
                resultPage = &page;
            }
        }
        return resultPage;
    }

    size_t totalAllocatedSize() {
        size_t result = 0;
        foreach(page; this.pages.asSlice) {
            result += page.memory.length;
        }
        return result;
    }

    void destroy() {
        foreach(page; this.pages.asSlice) {
            free(page.memory.ptr);
        }
    }

    void* alloc(size_t bytes) {
        size_t alignedAllocSize = (bytes / 8 + (bytes % 8 ? 1 : 0)) * 8; // Fuck it we ball
        // If it's already a multiple of 8 we don't have to round up

        MemoryArenaPage* page = this.pageWithBiggestAvailableChunk();

        if (page.availableSize < alignedAllocSize) {
            size_t sizeToMalloc = max(64 * alignedAllocSize, this.totalAllocatedSize);
            void* newMemory = malloc(sizeToMalloc);
            this.pages.append(MemoryArenaPage(
                memory: newMemory[0 .. sizeToMalloc],
                usedSize: alignedAllocSize,
            ));
            return newMemory;
        }

        page.usedSize += alignedAllocSize;
        return cast(void*)(cast(size_t)page.memory.ptr + page.usedSize - alignedAllocSize);
    }

    void reset() {} // Grand Respect

    /+

    // This could be useful if we have an arena containing one kind of objects and we wanna reserve
    // space for a certain amount of those objects up-front

    // Not used for now

    size_t reservedSize() {
        size_t result = 0;
        foreach(page; pages) {
            result += page.memory.length;
        }
    }

    void reserve(size_t sizeToReserve = SIXTY_FOUR_K) {
        if (this.reservedSize >= sizeToReserve) return;
        size_t sizeToMalloc = sizeToReserve - this.reservedSize;
        this.pages.append(MemoryArenaPage(
            memory: malloc(sizeToMalloc)[0 .. sizeToMalloc],
            usedSize: 0,
        ));
    }

    +/
}

} else {

struct ArenaAllocator {
    @nogc:

    void* baseAddress = null;
    size_t reservedSize = 0;
    size_t committedSize = 0;
    size_t usedSize = 0;

    void reserve(size_t sizeToReserve = FOUR_GIGABYTES) {
        baseAddress = reserveMemory(sizeToReserve);

        if (baseAddress == null) {
            fprintf(stderr, "%s: Failed to reserved arena memory of size %ld\n", __PRETTY_FUNCTION__.ptr, sizeToReserve);
            return;
        }

        reservedSize = sizeToReserve;
        debug(Arena) printf("Reserved arena memory at address %p\n", baseAddress);
    }

    void destroy() {
        debug(Arena) printf("Deleting arena memory %p\n", baseAddress);
        freeMemory(baseAddress, reservedSize);
        baseAddress = null;
        reservedSize = 0;
        committedSize = 0;
        usedSize = 0;
    }

    void* alloc(size_t bytes) {
        if (reservedSize == 0) reserve();
        debug(Arena) printf("Allocating %ld bytes of memory, available %ld, used %ld\n", bytes, committedSize - usedSize, usedSize);
        while (committedSize - usedSize < bytes) {
            // Start at page size, then double it
            size_t sizeToCommit = (committedSize == 0) ? getPageSize() : committedSize;
            if (!commitMemory(baseAddress + committedSize, sizeToCommit))
                return null;
            debug(Arena) printf("Commited %ld bytes of memory\n", sizeToCommit);
            committedSize += sizeToCommit;
        }
        void* returnAddress = baseAddress + usedSize;
        debug(Arena) printf("Return address for allocation is %p\n", returnAddress);
        usedSize += bytes;
        return returnAddress;
    }

    void reset() {
        usedSize = 0;
    }
}

}

version (Malloc_Arena) {

// TODO:
struct Array(T) {
    import core.stdc.stdlib;

    T* items;

    private size_t _count;
    size_t count() => _count;
    size_t count(size_t newCount) {
        assert(newCount <= count, "Cannot set an array to more elements than it has\n");
        this._count = newCount;
        return _count;
    }

    size_t capacity;

    void append(T t) {
        if (items == null) {
            items = cast(T*)malloc(64 * T.sizeof);
            capacity = 64;
            _count = 1;
            *items = t;
            return;
        }
        if (count >= capacity) {
            items = cast(T*)realloc(items, 2 * T.sizeof * capacity);
            capacity *= 2;
        }
        items[count] = t;
        _count++;
    }

    this(T[] elems...) {
        foreach (elem; elems) append(elem);
    }

    T[] asSlice() {
        return items[0 .. count];
    }

    void destroy() {
        free(items);
        _count = 0;
        capacity = 0;
    }
}

} else {

struct Array(T) {
    ArenaAllocator arena;
    private size_t _count;

    this(T[] elems...) {
        foreach (e; elems) {
            this.append(e);
        }
    }

    void append(T t) {
        T* mem = cast(T*)arena.alloc(T.sizeof);
        if (mem == null) return;
        *mem = t;
        _count++;
    }

    size_t count() => _count;
    size_t count(size_t newCount) {
        assert(newCount <= count, "Cannot set an array to more elements than it has\n");
        arena.usedSize -= (count - newCount) * T.sizeof;
        _count = newCount;
        return newCount;
    }

    T[] asSlice() {
         return cast(T[])(cast(T*)arena.baseAddress)[0 .. _count];
    }

    void destroy() {
        count = 0;
        arena.destroy();
    }
}

}

auto range(T)(Array!T array) @nogc {
    static struct Range {

    private:
        Array!T array;
        long index;
        long backIndex;

    public:
        bool empty() => index > backIndex;

        ref T front() {
            assert(index <= backIndex && index < length);
            return array.asSlice[index];
        }

        void popFront() { index++; }

        Range save() => this;

        ref T back() {
            assert(index <= backIndex && backIndex >= 0);
            return array.asSlice[backIndex];
        }

        void popBack() { backIndex--; }

        ref T opIndex(size_t i) {
            assert(index + i <= backIndex);
            return array.asSlice[index + i];
        }

        size_t length() => array.count;

        this(Array!T array) {
            this.array = array;
            this.index = 0;
            this.backIndex = array.count - 1;
        }
    }

    return Range(array);
}

void swap(R)(ref R range, long i, long j) {
    auto tmp = range[i];
    range[i] = range[j];
    range[j] = tmp;
}

long indexOf(R, F)(R range, scope F predicate) {
    long i;
    foreach (elem; range) {
        if (predicate(elem)) return i;
        i++;
    }
    return -1;
}

void sort(R, F)(R range, F comparator) {
    if (range.length <= 1) return;

    long partition(long lo, long hi) {
        auto pivot = range[hi];
        long i = lo;

        foreach (j; lo .. hi) {
            if (comparator(range[j], pivot)) {
                range.swap(i, j);
                i++;
            }
        }
        range.swap(i, hi);
        return i;
    }

    void qsort(long lo, long hi) {
        if (lo >= hi) return;
        long p = partition(lo, hi);
        qsort(lo, p - 1);
        qsort(p + 1, hi);
    }

    qsort(0, range.length - 1);
}

class ArenaHeap : NuHeap {
    @nogc:

    ArenaAllocator arena;
    // this(size_t sizeToReserve = FOUR_GIGABYTES) {
    //     arena.reserve(sizeToReserve);
    // }

    ~this() {
        arena.destroy();
    }

    override
    void* alloc(size_t bytes) {
        void* address = arena.alloc(bytes);
        debug(Arena) printf("%s: allocated %ld bytes at address %p\n", __PRETTY_FUNCTION__.ptr, bytes, address);
        return address;
    }

    override
    void* realloc(void* allocation, size_t bytes) {
        assert(0, "Unimplemented");
    }

    override
    void free(void* allocation) { }

    void reset() {
        arena.reset();
    }
}

class ObjectArena : NuObject {
    @nogc:

    ArenaHeap heap;
    Array!Object allocatedObjects;

    this() {
        heap = nogc_new!ArenaHeap;
    }

    ~this() {
        debug(Arena) printf("Destroying arena containing %ld objects\n", allocatedObjects.count);
        foreach(i, obj; allocatedObjects.asSlice()) {
            nogc_delete!(Object, false)(obj);
        }
        allocatedObjects.destroy();
        nogc_delete(heap);
    }

    T make(T, Args...)(Args args) {
        auto o = nogc_new!T(heap: heap, args);
        debug(Arena) printf("Allocated object o with pointer %p\n", o);
        allocatedObjects.append(o);
        return o;
    }

    void reset() {
        debug(Arena) printf("Resetting arena containing %ld objects\n", allocatedObjects.count);
        foreach(i, obj; allocatedObjects.asSlice()) {
            nogc_delete!(Object, false)(obj);
        }
        allocatedObjects.count = 0;
        heap.reset();
    }
}

struct Result(T, E) {
    union {
        T value;
        E error;
    }

    bool isValue;
    bool isError() => !isValue;

    T get() {
        assert(isValue, "Cannot get value for an erroneous result");
        return value;
    }

    static typeof(this) makeValue(T value) => typeof(this)(value: value, isValue: true);
    static typeof(this) makeError(E error) => typeof(this)(error: error, isValue: false);
}

struct StringBuilder {
    @nogc:
    Array!char data;

    void append(string s) {
        foreach (c; s) {
            data.append(c);
        }
    }

    string getStringView() {
        return cast(string) data.asSlice();
    }

    void destroy() {
        data.destroy();
    }

    void trimWhitespace() {
        size_t trailingWhitespaceLength = 0;
        foreach_reverse (c; data.range) {
            if (c == ' ' || c == '\t' || c == '\n') {
                trailingWhitespaceLength++;
            } else {
                data.count = data.count - trailingWhitespaceLength;
                return;
            }
        }
    }
}

auto split(string s, char sep) @nogc {
    static struct Range {
    @nogc:
    private:
        size_t cursor;
        size_t nextSep;

    public:
        string s;
        char sep;

        this(string s, char sep) {
            this.s = s;
            this.sep = sep;

            this.cursor  = 0;
            this.nextSep = 0;
            findNextSep();
        }

        void findNextSep() {
            foreach (i; cursor .. s.length) {
                if (s[i] == sep) {
                    nextSep = i;
                    return;
                }
            }
            nextSep = s.length - 1;
        }

        bool empty() => cursor >= s.length;

        string front() {
            return s[cursor .. nextSep + 1];
        }

        void popFront() {
            cursor = nextSep + 1;
            findNextSep();
        }
    }
    return Range(s, sep);
}

int ilength(string s) @nogc => cast(int)s.length;

T max(T)(T a, T b) {
    if (a > b) return a;
    return b;
}
