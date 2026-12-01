module utils;

import core.stdc.stdio;

import numem;
import numem.heap;

extern (C) @nogc {
    size_t getPageSize();
    void* reserveMemory(size_t sizeToReserve);
    void freeMemory(void* reservedMemoryBase, size_t reservedSize);
    bool commitMemory(void* commitStartAddress, size_t sizeToCommit);
}

enum FOUR_GIGABYTES = 4 * (1LU << 30);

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

    size_t indexOf(scope bool delegate(T) @nogc predicate) {
        foreach(i, elem; this.asSlice()) {
            if (predicate(elem)) return i;
        }
        return -1;
    }

    void sort(bool function(T, T) @nogc comparator) {
        if (this.count <= 1) return;

        size_t partition(size_t lo, size_t hi) {
            T pivot = this.asSlice[hi];
            size_t i = lo;

            foreach (j; lo .. hi) {
                if (comparator(this.asSlice[j], pivot)) {

                    T tmp = this.asSlice[i];
                    this.asSlice[i] = this.asSlice[j];
                    this.asSlice[j] = tmp;

                    i++;
                }
            }

            T tmp = this.asSlice[i];
            this.asSlice[i] = this.asSlice[hi];
            this.asSlice[hi] = tmp;

            return i;
        }

        void qsort(size_t lo, size_t hi) {
            if (lo >= hi) return;
            size_t p = partition(lo, hi);
            qsort(lo, p - 1);
            qsort(p + 1, hi);
        }

        qsort(0, this.count - 1);
    }

    void destroy() {
        count = 0;
        arena.destroy();
    }
}

class ArenaHeap : NuHeap {
    @nogc:

    ArenaAllocator arena;
    this(size_t sizeToReserve = FOUR_GIGABYTES) {
        arena.reserve(sizeToReserve);
    }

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
}

int ilength(string s) @nogc => cast(int)s.length;
